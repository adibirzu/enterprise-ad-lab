#!/usr/bin/env python3
"""
Generate config.json for Enterprise AD Lab from YAML user definitions.

Reads department/user specs from data/users/*.yml and produces the full
config.json compatible with GOAD Ansible roles.

Usage:
    python generate_users.py                  # Generate config.json
    python generate_users.py --validate       # Validate only, no output
    python generate_users.py --stats          # Print user statistics
"""

import argparse
import json
import os
import sys
from pathlib import Path

try:
    import yaml
except ImportError:
    print("ERROR: PyYAML required. Install with: pip install pyyaml")
    sys.exit(1)

SCRIPT_DIR = Path(__file__).parent
PROJECT_ROOT = SCRIPT_DIR.parent
DATA_DIR = PROJECT_ROOT / "data"
USERS_DIR = DATA_DIR / "users"
OUTPUT_FILE = DATA_DIR / "config.json"

# Maximum SAMAccountName length in AD
MAX_SAM_LENGTH = 20

# Known weak passwords for validation reporting
WEAK_PASSWORDS = {
    "Password1", "Welcome2024", "Summer2024", "Apex123",
    "password", "123456", "admin", "changeme",
}


def load_yaml(filepath):
    with open(filepath, "r") as f:
        return yaml.safe_load(f)


def validate_users(domain_file, users, domain_name):
    """Validate user entries for AD compatibility issues."""
    errors = []
    warnings = []
    sam_names = set()

    for username, user in users.items():
        # SAMAccountName length check
        if len(username) > MAX_SAM_LENGTH:
            errors.append(
                f"[{domain_name}] '{username}' exceeds {MAX_SAM_LENGTH} char SAM limit "
                f"({len(username)} chars)"
            )

        # Duplicate SAMAccountName within domain
        if username in sam_names:
            errors.append(f"[{domain_name}] Duplicate SAMAccountName: '{username}'")
        sam_names.add(username)

        # Required fields
        for field in ("firstname", "surname", "password", "groups", "path"):
            if field not in user:
                errors.append(
                    f"[{domain_name}] '{username}' missing required field: {field}"
                )

        # Weak password detection (warning, not error — these are intentional vulns)
        pwd = user.get("password", "")
        if pwd in WEAK_PASSWORDS:
            warnings.append(f"[{domain_name}] '{username}' has weak password: {pwd}")
        if pwd.lower() == username.lower():
            warnings.append(
                f"[{domain_name}] '{username}' password equals username"
            )

        # Password in description check
        desc = user.get("description", "")
        if pwd and pwd in desc:
            warnings.append(
                f"[{domain_name}] '{username}' password appears in description"
            )

    return errors, warnings


def validate_spns(all_domains):
    """Check for SPN conflicts across all domains."""
    spn_map = {}  # spn -> (domain, username)
    errors = []

    for domain_name, domain_data in all_domains.items():
        for username, user in domain_data.get("users", {}).items():
            for spn in user.get("spns", []):
                if spn in spn_map:
                    prev_domain, prev_user = spn_map[spn]
                    # Same SPN in different domains is OK (separate forests)
                    # But within same forest it's a conflict
                    if is_same_forest(domain_name, prev_domain):
                        errors.append(
                            f"SPN conflict in same forest: '{spn}' assigned to "
                            f"'{prev_user}@{prev_domain}' and '{username}@{domain_name}'"
                        )
                spn_map[spn] = (domain_name, username)

    return errors


def is_same_forest(domain1, domain2):
    """Check if two domains are in the same AD forest."""
    # apex.corp and eu.apex.corp are same forest
    # apexasia.com is separate forest
    forest1 = "apex.corp" if "apex.corp" in domain1 else domain1
    forest2 = "apex.corp" if "apex.corp" in domain2 else domain2
    return forest1 == forest2


def build_domain_config(yaml_data):
    """Convert YAML domain data to GOAD config.json domain format."""
    domain_name = yaml_data["domain"]
    netbios = yaml_data["netbios"]
    path_base = yaml_data["path_base"]

    # Build users dict (strip extra fields not in GOAD schema)
    users = {}
    for username, user in yaml_data.get("users", {}).items():
        entry = {
            "firstname": user["firstname"],
            "surname": user["surname"],
            "password": user["password"],
            "city": user.get("city", "-"),
            "description": user.get("description", ""),
            "groups": user.get("groups", []),
            "path": user["path"],
        }
        if "spns" in user:
            entry["spns"] = user["spns"]
        users[username] = entry

    # Build groups
    groups = {"universal": {}, "global": {}, "domainlocal": {}}
    for scope in ("universal", "global", "domainlocal"):
        for name, gdata in yaml_data.get("groups", {}).get(scope, {}).items():
            entry = {"path": gdata["path"]}
            if "managed_by" in gdata:
                entry["managed_by"] = gdata["managed_by"]
            if "members" in gdata:
                entry["members"] = gdata["members"]
            groups[scope][name] = entry

    domain_config = {
        "dc": yaml_data["dc_key"],
        "domain_password": "PLACEHOLDER_DOMAIN_PWD",
        "netbios_name": netbios,
        "organisation_units": yaml_data.get("organisation_units", {}),
        "groups": groups,
        "users": users,
    }

    return domain_config


def build_config():
    """Build the full config.json from YAML sources."""
    yaml_files = sorted(USERS_DIR.glob("*.yml"))
    if not yaml_files:
        print(f"ERROR: No YAML files found in {USERS_DIR}")
        sys.exit(1)

    all_domains = {}
    all_errors = []
    all_warnings = []

    for yf in yaml_files:
        data = load_yaml(yf)
        domain_name = data["domain"]

        # Validate
        errors, warnings = validate_users(yf.name, data.get("users", {}), domain_name)
        all_errors.extend(errors)
        all_warnings.extend(warnings)

        # Build domain config
        all_domains[domain_name] = build_domain_config(data)

    # Cross-domain SPN validation
    spn_errors = validate_spns(
        {dn: dd for dn, dd in all_domains.items()}
    )
    all_errors.extend(spn_errors)

    return all_domains, all_errors, all_warnings


def generate_full_config(all_domains):
    """Generate the complete config.json with hosts, domains, and vulnerability configs."""
    config = {
        "lab": {
            "hosts": {
                "dc01": {
                    "hostname": "hq-dc01",
                    "type": "dc",
                    "local_admin_password": "Hq-DC01!Apex2024",
                    "domain": "apex.corp",
                    "path": "DC=apex,DC=corp",
                    "local_groups": {
                        "Administrators": [
                            "APEX\\marcus.reid",
                            "APEX\\derek.hoffman",
                            "APEX\\DroneShopAdmins"
                        ],
                        "Remote Desktop Users": [
                            "APEX\\Executives",
                            "APEX\\ITOps"
                        ]
                    },
                    "scripts": ["sidhistory.ps1"],
                    "vulns": ["disable_firewall"],
                    "security": ["account_is_sensitive"],
                    "security_vars": {
                        "account_is_sensitive": {
                            "marcus_reid": {"account": "marcus.reid"}
                        }
                    }
                },
                "dc02": {
                    "hostname": "eu-dc01",
                    "type": "dc",
                    "local_admin_password": "Eu-DC01!Apex2024",
                    "domain": "eu.apex.corp",
                    "path": "DC=eu,DC=apex,DC=corp",
                    "local_groups": {
                        "Administrators": [
                            "EU\\stefan.bauer",
                            "EU\\pierre.martin"
                        ],
                        "Remote Desktop Users": [
                            "EU\\EUAdmins"
                        ]
                    },
                    "scripts": [
                        "asrep_roasting.ps1",
                        "constrained_delegation.ps1",
                        "ntlm_relay.ps1",
                        "responder.ps1",
                        "gpo_abuse.ps1",
                        "rdp_scheduler.ps1"
                    ],
                    "vulns": [
                        "disable_firewall", "directory", "credentials",
                        "autologon", "files", "enable_llmnr",
                        "enable_nbt-ns", "shares"
                    ],
                    "vulns_vars": {
                        "directory": {
                            "setup": "c:\\setup"
                        },
                        "credentials": {
                            "TERMSRV/eu-app01": {
                                "username": "EU\\stefan.bauer",
                                "secret": "St3f@n_VPEng!",
                                "runas": "EU\\stefan.bauer",
                                "runas_password": "St3f@n_VPEng!"
                            }
                        },
                        "autologon": {
                            "stefan.bauer": {
                                "username": "EU\\stefan.bauer",
                                "password": "St3f@n_VPEng!"
                            }
                        },
                        "files": {
                            "rdp": {
                                "src": "dc02/bot_rdp.ps1",
                                "dest": "c:\\setup\\bot_rdp.ps1"
                            },
                            "sysvol_fake_script": {
                                "src": "dc02/sysvol_scripts/script.ps1",
                                "dest": "C:\\Windows\\SYSVOL\\domain\\scripts\\script.ps1"
                            },
                            "sysvol_secret": {
                                "src": "dc02/sysvol_scripts/secret.ps1",
                                "dest": "C:\\Windows\\SYSVOL\\domain\\scripts\\secret.ps1"
                            }
                        }
                    }
                },
                "srv02": {
                    "hostname": "eu-app01",
                    "type": "server",
                    "local_admin_password": "Eu-App01!Apex2024",
                    "domain": "eu.apex.corp",
                    "path": "DC=eu,DC=apex,DC=corp",
                    "use_laps": False,
                    "local_groups": {
                        "Administrators": [
                            "EU\\pierre.martin"
                        ],
                        "Remote Desktop Users": [
                            "EU\\EngineeringTeam",
                            "EU\\EUAdmins"
                        ]
                    },
                    "scripts": [],
                    "vulns": [
                        "directory", "disable_firewall", "openshares",
                        "files", "permissions"
                    ],
                    "vulns_vars": {
                        "directory": {
                            "shares": "C:\\shares",
                            "all": "C:\\shares\\all"
                        },
                        "files": {
                            "website": {
                                "src": "srv02/wwwroot",
                                "dest": "C:\\inetpub\\"
                            },
                            "letter_in_shares": {
                                "src": "srv02/all/memo.txt",
                                "dest": "C:\\shares\\all\\memo.txt"
                            }
                        },
                        "permissions": {
                            "IIS_IUSRS_upload": {
                                "path": "C:\\inetpub\\wwwroot\\upload",
                                "user": "IIS_IUSRS",
                                "rights": "FullControl"
                            }
                        }
                    },
                    "mssql": {
                        "sa_password": "Sup1_sa_P@ssw0rd!",
                        "svcaccount": "sql_svc",
                        "sysadmins": [
                            "EU\\stefan.bauer"
                        ],
                        "executeaslogin": {
                            "EU\\elena.rossi": "sa",
                            "EU\\marco.ricci": "EU\\stefan.bauer"
                        },
                        "executeasuser": {
                            "elena_master_dbo": {
                                "user": "EU\\elena.rossi",
                                "db": "master",
                                "impersonate": "dbo"
                            },
                            "elena_msdb_dbo": {
                                "user": "EU\\elena.rossi",
                                "db": "msdb",
                                "impersonate": "dbo"
                            }
                        },
                        "linked_servers": {
                            "APACDB01": {
                                "data_src": "apac-db01.apexasia.com",
                                "users_mapping": [
                                    {
                                        "local_login": "EU\\stefan.bauer",
                                        "remote_login": "sa",
                                        "remote_password": "sa_P@ssw0rd!APAC"
                                    }
                                ]
                            }
                        }
                    }
                },
                "dc03": {
                    "hostname": "apac-dc01",
                    "type": "dc",
                    "local_admin_password": "Apac-DC01!Apex24",
                    "domain": "apexasia.com",
                    "path": "DC=apexasia,DC=com",
                    "local_groups": {
                        "Administrators": [
                            "APAC\\kenji.tanaka"
                        ],
                        "Remote Desktop Users": [
                            "APAC\\APACManagement"
                        ]
                    },
                    "scripts": ["asrep_roasting2.ps1"],
                    "vulns": ["ntlmdowngrade", "disable_firewall"]
                },
                "srv03": {
                    "hostname": "apac-db01",
                    "type": "server",
                    "local_admin_password": "Apac-DB01!Apex24",
                    "domain": "apexasia.com",
                    "path": "DC=apexasia,DC=com",
                    "use_laps": True,
                    "local_groups": {
                        "Administrators": [
                            "APAC\\deepak.joshi"
                        ]
                    },
                    "Remote Desktop Users": [
                        "APAC\\APACEngineering"
                    ],
                    "scripts": [],
                    "vulns": ["openshares", "disable_firewall"],
                    "security": ["enable_run_as_ppl"],
                    "mssql": {
                        "sa_password": "sa_P@ssw0rd!APAC",
                        "svcaccount": "sql_svc",
                        "sysadmins": [
                            "APAC\\deepak.joshi"
                        ],
                        "executeaslogin": {
                            "APAC\\takeshi.mori": "sa"
                        },
                        "executeasuser": {},
                        "linked_servers": {
                            "EUAPP01": {
                                "data_src": "eu-app01.eu.apex.corp",
                                "users_mapping": [
                                    {
                                        "local_login": "APAC\\deepak.joshi",
                                        "remote_login": "sa",
                                        "remote_password": "Sup1_sa_P@ssw0rd!"
                                    }
                                ]
                            }
                        }
                    }
                }
            },
            "domains": {}
        }
    }

    # Merge domain configs with additional settings
    for domain_name, domain_data in all_domains.items():
        # Set domain passwords from host config
        if domain_name == "apex.corp":
            domain_data["domain_password"] = "Hq-DC01!Apex2024"
            domain_data["trust"] = "apexasia.com"
            domain_data["laps_path"] = "OU=Laps,DC=apex,DC=corp"
            domain_data["ca_server"] = "hq-dc01"
            domain_data["laps_readers"] = []
            domain_data["multi_domain_groups_member"] = {
                "CrossDomainAccess": [
                    "apexasia.com\\kenji.tanaka"
                ]
            }
            domain_data["gmsa"] = {
                "gmsa_account": {
                    "gMSA_Name": "gmsaApex",
                    "gMSA_FQDN": "gmsaApex.apex.corp",
                    "gMSA_SPNs": ["HTTP/hq-dc01", "HTTP/hq-dc01.apex.corp"],
                    "gMSA_HostNames": ["hq-dc01"]
                }
            }
            # ACL abuse chain
            domain_data["acls"] = {
                # Chain: tyler.jackson -> ForceChangePassword -> lisa.chen
                "forcechangepassword_tyler_lisa": {
                    "for": "tyler.jackson", "to": "lisa.chen",
                    "right": "Ext-User-Force-Change-Password", "inheritance": "None"
                },
                # Chain: lisa.chen -> GenericWrite -> kevin.brooks
                "genericwrite_lisa_kevin": {
                    "for": "lisa.chen", "to": "kevin.brooks",
                    "right": "GenericWrite", "inheritance": "None"
                },
                # Chain: kevin.brooks -> WriteDacl -> brian.kowalski
                "writedacl_kevin_brian": {
                    "for": "kevin.brooks", "to": "brian.kowalski",
                    "right": "WriteDacl", "inheritance": "None"
                },
                # Chain: brian.kowalski -> Self-Membership -> SecurityOps
                "selfmembership_brian_secops": {
                    "for": "brian.kowalski", "to": "SecurityOps",
                    "right": "Ext-Self-Self-Membership", "inheritance": "None"
                },
                # Chain: SecurityOps -> AddMember -> ITOps
                "addmember_secops_itops": {
                    "for": "SecurityOps", "to": "ITOps",
                    "right": "Ext-Write-Self-Membership", "inheritance": "All"
                },
                # Chain: ITOps -> WriteOwner -> DroneShopAdmins
                "writeowner_itops_droneshop": {
                    "for": "ITOps", "to": "DroneShopAdmins",
                    "right": "WriteOwner", "inheritance": "None"
                },
                # Chain: DroneShopAdmins -> GenericAll -> derek.hoffman
                "genericall_droneshop_derek": {
                    "for": "DroneShopAdmins", "to": "derek.hoffman",
                    "right": "GenericAll", "inheritance": "None"
                },
                # derek.hoffman -> GenericAll -> DC
                "genericall_derek_dc": {
                    "for": "derek.hoffman", "to": "hq-dc01$",
                    "right": "GenericAll", "inheritance": "None"
                },
                # Cross-domain: CrossDomainAccess -> GenericAll -> DC
                "genericall_crossdomain_dc": {
                    "for": "CrossDomainAccess", "to": "hq-dc01$",
                    "right": "GenericAll", "inheritance": "None"
                },
                # nina.patel -> GenericAll -> Domain Admins (DA takeover path)
                "genericall_nina_da": {
                    "for": "nina.patel", "to": "Domain Admins",
                    "right": "GenericAll", "inheritance": "None"
                },
                "genericall_nina_da_holder": {
                    "for": "nina.patel",
                    "to": "CN=AdminSDHolder,CN=System,DC=apex,DC=corp",
                    "right": "GenericAll", "inheritance": "None"
                },
                # GPO abuse: laura.hansen can edit GPO in IT OU
                "writedacl_laura_it": {
                    "for": "laura.hansen",
                    "to": "OU=IT,DC=apex,DC=corp",
                    "right": "WriteDacl", "inheritance": "None"
                }
            }

        elif domain_name == "eu.apex.corp":
            domain_data["domain_password"] = "Eu-DC01!Apex2024"
            domain_data["trust"] = ""
            domain_data["laps_path"] = "OU=Laps,DC=eu,DC=apex,DC=corp"
            domain_data["multi_domain_groups_member"] = {}
            domain_data["acls"] = {
                "anonymous_rpc": {
                    "for": "NT AUTHORITY\\ANONYMOUS LOGON",
                    "to": "DC=eu,DC=apex,DC=corp",
                    "right": "ReadProperty", "inheritance": "All"
                },
                "anonymous_rpc2": {
                    "for": "NT AUTHORITY\\ANONYMOUS LOGON",
                    "to": "DC=eu,DC=apex,DC=corp",
                    "right": "GenericExecute", "inheritance": "All"
                }
            }

        elif domain_name == "apexasia.com":
            domain_data["domain_password"] = "Apac-DC01!Apex24"
            domain_data["trust"] = "apex.corp"
            domain_data["ca_server"] = "apac-db01"
            domain_data["laps_path"] = "OU=Laps,DC=apexasia,DC=com"
            domain_data["laps_readers"] = [
                "takeshi.mori",
                "HQBridge"
            ]
            domain_data["multi_domain_groups_member"] = {
                "HQBridge": [
                    "apex.corp\\Executives"
                ]
            }
            domain_data["gmsa"] = {
                "gmsa_account": {
                    "gMSA_Name": "gmsaAPAC",
                    "gMSA_FQDN": "gmsaAPAC.apexasia.com",
                    "gMSA_SPNs": ["HTTP/apac-db01", "HTTP/apac-db01.apexasia.com"],
                    "gMSA_HostNames": ["apac-db01"]
                }
            }
            domain_data["acls"] = {
                # APAC chain
                "genericall_deepak_wei": {
                    "for": "deepak.joshi", "to": "wei.zhang",
                    "right": "GenericAll", "inheritance": "None"
                },
                "genericall_hqbridge_takeshi": {
                    "for": "HQBridge", "to": "takeshi.mori",
                    "right": "GenericAll", "inheritance": "None"
                },
                "genericall_esc4_deepak": {
                    "for": "deepak.joshi",
                    "to": "CN=ESC4,CN=Certificate Templates,CN=Public Key Services,CN=Services,CN=Configuration,DC=apexasia,DC=com",
                    "right": "GenericAll", "inheritance": "None"
                },
                "writeproperty_wei_takeshi": {
                    "for": "wei.zhang", "to": "takeshi.mori",
                    "right": "WriteProperty", "inheritance": "All"
                },
                "genericwrite_hqbridge_apacdb01": {
                    "for": "HQBridge", "to": "apac-db01$",
                    "right": "GenericWrite", "inheritance": "None"
                },
                "genericall_ravi_deepak": {
                    "for": "ravi.patel", "to": "deepak.joshi",
                    "right": "GenericAll", "inheritance": "None"
                },
                "genericall_gmsa_kenji": {
                    "for": "gmsaAPAC$", "to": "kenji.tanaka",
                    "right": "GenericAll", "inheritance": "None"
                }
            }

        config["lab"]["domains"][domain_name] = domain_data

    return config


def print_stats(all_domains):
    """Print user and group statistics."""
    total = 0
    print("\n=== Enterprise AD Lab - User Statistics ===\n")
    for domain_name in sorted(all_domains.keys()):
        dd = all_domains[domain_name]
        users = dd.get("users", {})
        count = len(users)
        total += count

        # Count by department (from path)
        depts = {}
        for u in users.values():
            path = u.get("path", "")
            dept = "Unknown"
            if "OU=" in path:
                dept = path.split("OU=")[1].split(",")[0]
            elif "CN=Users" in path:
                dept = "Default"
            depts[dept] = depts.get(dept, 0) + 1

        print(f"  {domain_name} ({dd.get('netbios_name', '?')}): {count} users")
        for dept in sorted(depts.keys()):
            print(f"    {dept}: {depts[dept]}")

    print(f"\n  TOTAL: {total} users across {len(all_domains)} domains\n")

    # Vulnerability summary
    weak_count = 0
    pwd_username = 0
    pwd_in_desc = 0
    spn_count = 0
    for dd in all_domains.values():
        for uname, user in dd.get("users", {}).items():
            pwd = user.get("password", "")
            if pwd in WEAK_PASSWORDS:
                weak_count += 1
            if pwd.lower() == uname.lower():
                pwd_username += 1
            if pwd and pwd in user.get("description", ""):
                pwd_in_desc += 1
            if user.get("spns"):
                spn_count += 1

    print("  === Vulnerability Properties ===")
    print(f"    Weak passwords: {weak_count}")
    print(f"    Password = username: {pwd_username}")
    print(f"    Password in description: {pwd_in_desc}")
    print(f"    Accounts with SPNs: {spn_count}")
    print()


def main():
    parser = argparse.ArgumentParser(description="Generate Enterprise AD Lab config")
    parser.add_argument("--validate", action="store_true", help="Validate only")
    parser.add_argument("--stats", action="store_true", help="Print statistics")
    parser.add_argument("--output", type=str, default=str(OUTPUT_FILE),
                        help="Output file path")
    args = parser.parse_args()

    all_domains, errors, warnings = build_config()

    # Print warnings
    for w in warnings:
        print(f"  WARN: {w}")

    # Print errors
    if errors:
        print("\nERRORS:")
        for e in errors:
            print(f"  ERROR: {e}")
        print(f"\n{len(errors)} error(s) found. Fix before generating config.")
        sys.exit(1)

    if args.stats or args.validate:
        print_stats(all_domains)

    if args.validate:
        print("Validation passed!")
        return

    # Generate full config
    config = generate_full_config(all_domains)

    output_path = Path(args.output)
    with open(output_path, "w") as f:
        json.dump(config, f, indent=4)

    total_users = sum(
        len(d.get("users", {}))
        for d in config["lab"]["domains"].values()
    )
    print(f"\nGenerated {output_path} with {total_users} users across "
          f"{len(config['lab']['domains'])} domains")


if __name__ == "__main__":
    main()
