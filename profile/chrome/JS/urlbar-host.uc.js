// ==UserScript==
// @name           urlbar-host-only
// @description    Show only hostname (no www, no path) in urlbar when unfocused, bar width fits text
// @include        main
// ==/UserScript==

(async () => {
  try {
    await new Promise(res => {
      if (window.gBrowserInit && gBrowserInit.delayedStartupFinished) return res();
      const obs = subject => {
        if (subject === window) {
          Services.obs.removeObserver(obs, "browser-delayed-startup-finished");
          res();
        }
      };
      Services.obs.addObserver(obs, "browser-delayed-startup-finished");
    });

    const input = window.gURLBar?.inputField || document.getElementById("urlbar-input");
    const urlbar = window.gURLBar?.textbox || document.getElementById("urlbar");
    const container =
      document.getElementById("urlbar-input-container") ||
      input?.closest(".urlbar-input-container") ||
      input?.parentElement;
    const wrap = urlbar?.closest("#urlbar-container") || urlbar?.parentElement;

    if (!input || !urlbar || !container || !wrap) {
      console.error("urlbar-host-only: missing", {
        input: !!input, urlbar: !!urlbar, container: !!container, wrap: !!wrap,
      });
      return;
    }

    container.style.position = "relative";

    const label = document.createElement("div");
    label.id = "host-label";
    const textSpan = document.createElement("span");
    label.appendChild(textSpan);
    container.appendChild(label);

    // shrink bar to text width (text + icons on both sides)
    const sizeToText = () => {
      if (!urlbar.hasAttribute("hostonly")) {
        wrap.removeAttribute("hostwidth");
        wrap.style.removeProperty("--host-w");
        return;
      }
      const ub = urlbar.getBoundingClientRect();
      const ip = input.getBoundingClientRect();
      const side = Math.max(ip.left - ub.left, ub.right - ip.right);
      const textW = textSpan.getBoundingClientRect().width;
      wrap.style.setProperty("--host-w", Math.ceil(textW + side * 2 + 16) + "px");
      wrap.setAttribute("hostwidth", "");
    };

    const update = () => {
      let host = "";
      try {
        const uri = gBrowser.selectedBrowser.currentURI;
        if (uri.scheme === "http" || uri.scheme === "https") {
          host = uri.host.replace(/^www\./, "");
        }
      } catch (e) {}
      textSpan.textContent = host;
      urlbar.toggleAttribute("hostonly", !!host);
      sizeToText();
    };

    gBrowser.tabContainer.addEventListener("TabSelect", update);
    gBrowser.addTabsProgressListener({
      onLocationChange(browser) {
        if (browser === gBrowser.selectedBrowser) update();
      },
    });
    // re-fit after leaving the bar
    input.addEventListener("blur", () => setTimeout(update, 50));
    update();
    console.log("urlbar-host-only: loaded, host =", textSpan.textContent);
  } catch (e) {
    console.error("urlbar-host-only failed:", e);
  }
})();