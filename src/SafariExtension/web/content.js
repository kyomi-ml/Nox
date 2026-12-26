// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
(() => {
    "use strict";
    if (window.top !== window) return;

    const attemptedKey = "kyotok.safari.attempted";
    const manualKey = "kyotok.safari.manual";
    const delay = 1800;
    const excludedHosts = /^(ads|business|developers|seller|shop|support|newsroom|careers|effecthouse)\./;
    const excludedPaths = /^\/(login|signup|logout|legal|privacy|terms|business|creators?|about|support|safety|embed|developers?|ads|link|transparency|coin|wallet|setting)(?:\/|$)/i;
    const contentPaths = [
        /^\/@[^/]+\/?$/,
        /^\/@[^/]+\/(?:video|photo)\/\d+\/?$/,
        /^\/@[^/]+\/live\/?$/,
        /^\/(?:video|photo|v)\/\d+(?:\.html)?\/?$/,
        /^\/t\/[^/]+\/?$/,
        /^\/(?:tag|music|discover|place|collection|playlist)\/[^/]+\/?$/,
    ];
    const fallback = {
        open: "Open in KyoTok",
        stay: "Stay in Safari",
        autoStatus: "Opening in KyoTok shortly",
        manualStatus: "Continue in KyoTok or Safari",
    };

    let lastLocation = "";
    let target = "";
    let dismissed = "";
    let timer = null;
    let activePrompt;

    function getFlag(key) {
        try { return sessionStorage.getItem(key) === "1"; }
        catch { return false; }
    }

    function setFlag(key) {
        try { sessionStorage.setItem(key, "1"); }
        catch {}
    }

    let attempted = getFlag(attemptedKey);
    let manual = getFlag(manualKey);
    try { sessionStorage.removeItem("kyotok.handed"); } catch {}

    function text(key) {
        const extension = typeof browser === "object" ? browser : typeof chrome === "object" ? chrome : null;
        return extension?.i18n?.getMessage(key) || fallback[key];
    }

    function destination(href) {
        let url;
        try { url = new URL(href); } catch { return ""; }
        if (!["https:", "http:"].includes(url.protocol) || url.username || url.password || url.port) return "";
        const host = url.hostname.toLowerCase();
        if (host === "vm.tiktok.com" || host === "vt.tiktok.com")
            return /^\/[a-z0-9_-]+\/?$/i.test(url.pathname) ? href : "";
        if ((host !== "tiktok.com" && !host.endsWith(".tiktok.com")) || excludedHosts.test(host)) return "";
        if (excludedPaths.test(url.pathname)) return "";
        return url.pathname === "/" || contentPaths.some(pattern => pattern.test(url.pathname)) ? href : "";
    }

    function cancel() {
        if (timer !== null) clearTimeout(timer);
        timer = null;
    }

    function handOff() {
        const current = destination(window.location.href);
        if (!current || current !== target || document.visibilityState !== "visible") { sync(); return; }
        cancel();
        attempted = true;
        setFlag(attemptedKey);
        show(false);
        try { window.location.href = "kyotok://open?url=" + encodeURIComponent(current); }
        catch {}
    }

    function stay() {
        const current = destination(window.location.href);
        if (!current || current !== target) { sync(); return; }
        cancel();
        manual = true;
        setFlag(manualKey);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        dismissed = target;
        hide();
    }

    function button(label, primary, handler) {
        const control = document.createElement("button");
        control.type = "button";
        control.textContent = text(label);
        Object.assign(control.style, {
            flex: "1 1 7rem", minHeight: "44px", padding: "8px 10px", borderRadius: "12px",
            border: "1px solid rgba(135, 205, 157, .30)", cursor: "pointer", font: "600 14px -apple-system, system-ui, sans-serif",
            background: primary ? "#47a76a" : "#1a2a20", color: primary ? "#03170b" : "#e6f5ea",
        });
        control.addEventListener("click", event => { event.preventDefault(); handler(); });
        return control;
    }

    function show(automatic) {
        if (!activePrompt) {
            const parent = document.documentElement;
            if (!parent) return;
            const host = document.createElement("div");
            host.id = "kyotok-safari-handoff";
            Object.assign(host.style, {
                position: "fixed", zIndex: "2147483647", left: "50%", transform: "translateX(-50%)",
                bottom: "calc(env(safe-area-inset-bottom, 0px) + 16px)",
                width: "min(360px, calc(100vw - 24px))", pointerEvents: "none",
            });
            const root = host.attachShadow({ mode: "closed" });
            const surface = document.createElement("div");
            Object.assign(surface.style, {
                boxSizing: "border-box", padding: "10px", colorScheme: "dark", pointerEvents: "auto",
                color: "#e6f5ea", background: "#0b1510", border: "1px solid rgba(117, 186, 139, .42)",
                borderRadius: "18px", boxShadow: "0 8px 28px rgba(0,0,0,.45)",
                font: "500 13px -apple-system, system-ui, sans-serif",
            });
            const caption = document.createElement("p");
            caption.setAttribute("role", "status");
            Object.assign(caption.style, { margin: "0 0 8px", padding: "0 2px", textAlign: "center", color: "#b4cabb" });
            const controls = document.createElement("div");
            Object.assign(controls.style, { display: "flex", flexWrap: "wrap", gap: "6px" });
            controls.append(button("stay", false, stay), button("open", true, handOff));
            surface.append(caption, controls);
            root.appendChild(surface);
            parent.appendChild(host);
            activePrompt = { host, caption };
        }
        activePrompt.caption.textContent = text(automatic ? "autoStatus" : "manualStatus");
    }

    function hide() {
        activePrompt?.host.remove();
        activePrompt = undefined;
    }

    function sync() {
        lastLocation = window.location.href;
        const next = destination(lastLocation);
        if (target !== next) {
            cancel();
            target = next;
            dismissed = "";
        }
        if (!target || target === dismissed) { hide(); return; }
        attempted ||= getFlag(attemptedKey);
        manual ||= getFlag(manualKey);
        const automatic = !attempted && !manual && document.visibilityState === "visible";
        show(automatic);
        if (automatic && timer === null) timer = setTimeout(handOff, delay);
        if (!automatic) cancel();
    }

    function start() {
        sync();
        new MutationObserver(() => {
            if (window.location.href !== lastLocation) sync();
        }).observe(document.documentElement, { childList: true, subtree: true });
    }

    for (const event of ["pageshow", "popstate", "hashchange"]) window.addEventListener(event, sync);
    document.addEventListener("visibilitychange", sync);
    if (document.documentElement) start();
    else document.addEventListener("DOMContentLoaded", start, { once: true });
})();
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
