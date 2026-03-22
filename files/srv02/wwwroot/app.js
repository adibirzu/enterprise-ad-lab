(function () {
  const cfg = window.__APEX_PORTAL_CONFIG__ || {};
  const apm = window.__APEX_PORTAL_APM__ || {};

  const defaultLinks = {
    portal: cfg.links && cfg.links.portal ? cfg.links.portal : "",
    crm: cfg.links && cfg.links.crm ? cfg.links.crm : "",
    shop: cfg.links && cfg.links.shop ? cfg.links.shop : "",
    ops: cfg.links && cfg.links.ops ? cfg.links.ops : "",
    controlPlane: cfg.links && cfg.links.controlPlane ? cfg.links.controlPlane : ""
  };

  const appCards = [
    {
      title: "Seven Kingdoms Portal",
      description: "Baseline portal and synthetic user-facing traffic entry point.",
      href: defaultLinks.portal
    },
    {
      title: "Enterprise CRM",
      description: "Business workflow portal with ATP-backed data and app observability.",
      href: defaultLinks.crm
    },
    {
      title: "Cloud Native Shop",
      description: "MuShop / Drone Shop demo flow for customer-facing commerce paths.",
      href: defaultLinks.shop
    },
    {
      title: "Operations Portal",
      description: "Start, stop, stress, and monitor the demo estate from one page.",
      href: defaultLinks.ops
    },
    {
      title: "Control Plane",
      description: "Management API and deployment control surface for OCI-DEMO.",
      href: defaultLinks.controlPlane
    },
    {
      title: "Secure Document Exchange",
      description: "Placeholder internal workflow area for partner document upload.",
      href: "/upload/"
    }
  ];

  function text(id, value) {
    const node = document.getElementById(id);
    if (node) node.textContent = value;
  }

  function link(id, href, fallback) {
    const node = document.getElementById(id);
    if (!node) return;
    if (href) {
      node.href = href;
      node.textContent = href;
    } else {
      node.removeAttribute("href");
      node.textContent = fallback;
    }
  }

  function renderCards() {
    const root = document.getElementById("app-grid");
    if (!root) return;
    root.innerHTML = "";
    appCards.forEach((card) => {
      const article = document.createElement("article");
      article.className = "app-card";

      const title = document.createElement("h3");
      title.textContent = card.title;
      article.appendChild(title);

      const desc = document.createElement("p");
      desc.textContent = card.description;
      article.appendChild(desc);

      const action = document.createElement(card.href ? "a" : "span");
      action.className = "button";
      action.textContent = card.href ? "Open" : "Pending";
      if (card.href) {
        action.href = card.href;
        if (/^https?:\/\//.test(card.href)) {
          action.target = "_blank";
          action.rel = "noreferrer";
        }
      }
      article.appendChild(action);
      root.appendChild(article);
    });
  }

  function initIdentity() {
    const ready = !!(cfg.identity && cfg.identity.federationReady);
    const dot = document.getElementById("identity-dot");
    if (dot && ready) dot.classList.add("ok");
    text("identity-summary", ready ? "ADFS to OCI Identity Domains federation ready" : "Federation not completed yet; portal is operating in public landing-page mode");
    text("identity-state", ready ? "Ready" : "Pending ADFS to IDCS completion");
    link("adfs-url", cfg.identity && cfg.identity.adfsMetadataUrl, "Not configured");
  }

  function initObservability() {
    text("apm-endpoint", apm.ociDataUploadEndpoint || "Not configured");
    text("log-pipeline", cfg.observability && cfg.observability.logSink ? cfg.observability.logSink : "Pending");
    text("runtime-platform", cfg.observability && cfg.observability.runtime ? cfg.observability.runtime : "OKE");
    text("apex-url", "Portal endpoint: " + (cfg.apexUrl || window.location.origin));

    if (apm.ociDataUploadEndpoint && !document.querySelector('script[data-apmrum="true"]')) {
      window.apmrum = window.apmrum || {};
      window.apmrum.serviceName = "ApexGlobalSolutionsPortal";
      window.apmrum.webApplication = "ApexGlobalSolutionsPortal";
      window.apmrum.ociDataUploadEndpoint = apm.ociDataUploadEndpoint;
      if (apm.OracleAPMPublicDataKey) {
        window.apmrum.OracleAPMPublicDataKey = apm.OracleAPMPublicDataKey;
      }
      const script = document.createElement("script");
      script.src = apm.ociDataUploadEndpoint + "/static/jslib/apmrum.min.js";
      script.async = true;
      script.dataset.apmrum = "true";
      document.head.appendChild(script);
    }
  }

  renderCards();
  initIdentity();
  initObservability();
})();
