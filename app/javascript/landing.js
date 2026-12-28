// The landing pages' only script. Loaded on its own (not through the import
// map) so a visitor from an ad does not download the app's JavaScript.
//
// Events go to our own server and are re-dispatched as "landing:track" on
// window. Google Analytics and the Meta Pixel get them too, but only when their
// IDs are configured and the visitor has agreed.

const root = document.documentElement
const config = document.body.dataset
const CONSENT_KEY = "bw_consent"

// --- Storage: private modes can refuse it, which must not break the page ---

function read(storage, key) {
  try { return window[storage].getItem(key) } catch { return null }
}

function write(storage, key, value) {
  try { window[storage].setItem(key, value) } catch { /* not remembered */ }
}

// A random id for this tab's visit. No cookie, and gone when the tab closes.
function visitId() {
  let id = read("sessionStorage", "bw_visit")
  if (!id) {
    id = crypto.randomUUID?.() ?? ""
    write("sessionStorage", "bw_visit", id)
  }
  return id
}

// --- Events ----------------------------------------------------------------

const waitingForConsent = []
let vendorsLoaded = false

function utmParams() {
  return Object.fromEntries([...new URLSearchParams(location.search)].filter(([key]) => key.startsWith("utm_")))
}

function track(event, properties = {}) {
  const details = { page: location.pathname, campaign: config.campaign ?? "", locale: root.lang, ...utmParams(), ...properties }

  const body = new FormData()
  Object.entries({ event, visit_id: visitId(), ...details }).forEach(([key, value]) => body.append(key, value))
  if (!navigator.sendBeacon?.(config.eventsUrl, body)) {
    fetch(config.eventsUrl, { method: "POST", body, keepalive: true }).catch(() => {})
  }

  window.dispatchEvent(new CustomEvent("landing:track", { detail: { event, ...details } }))
  if (vendorsLoaded) sendToVendors(event, details)
  else if (hasVendors) waitingForConsent.push([event, details])
}

// --- Third parties ---------------------------------------------------------

const hasVendors = Boolean(config.gaId || config.pixelId)

function sendToVendors(event, details) {
  window.gtag?.("event", event, details)
  window.fbq?.("trackCustom", event, details)
}

function loadScript(src) {
  const script = document.createElement("script")
  script.async = true
  script.src = src
  document.head.append(script)
}

function loadVendors() {
  if (vendorsLoaded) return
  vendorsLoaded = true

  if (config.gaId) {
    window.dataLayer = window.dataLayer || []
    window.gtag = function () { window.dataLayer.push(arguments) }
    window.gtag("js", new Date())
    window.gtag("config", config.gaId)
    loadScript(`https://www.googletagmanager.com/gtag/js?id=${encodeURIComponent(config.gaId)}`)
  }

  if (config.pixelId) {
    const fbq = function () { fbq.callMethod ? fbq.callMethod(...arguments) : fbq.queue.push(arguments) }
    Object.assign(fbq, { push: fbq, loaded: true, version: "2.0", queue: [] })
    window.fbq = window._fbq = fbq
    fbq("init", config.pixelId)
    fbq("track", "PageView")
    loadScript("https://connect.facebook.net/en_US/fbevents.js")
  }

  waitingForConsent.splice(0).forEach(([event, details]) => sendToVendors(event, details))
}

function setUpConsent() {
  const banner = document.getElementById("consent")
  if (!banner) return

  const choice = read("localStorage", CONSENT_KEY)
  if (choice === "granted") loadVendors()
  // Wait for the first scroll: on a phone the notice would cover the download
  // button, and nothing is loaded before the answer anyway.
  else if (choice === null) window.addEventListener("scroll", () => { banner.hidden = false }, { once: true, passive: true })

  document.addEventListener("click", ({ target }) => {
    if (target.closest("[data-consent-open]")) banner.hidden = false

    const answer = target.closest("[data-consent]")?.dataset.consent
    if (!answer) return

    write("localStorage", CONSENT_KEY, answer)
    banner.hidden = true
    if (answer === "granted") loadVendors()
    // A loaded tag cannot be unloaded; a fresh page simply will not load it.
    else if (vendorsLoaded) location.reload()
  })
}

// --- Page ------------------------------------------------------------------

function setUpReveal() {
  const sections = document.querySelectorAll("[data-reveal]")
  if (!("IntersectionObserver" in window)) return

  root.classList.add("landing-js")
  const observer = new IntersectionObserver((entries) => {
    entries.filter((entry) => entry.isIntersecting).forEach(({ target }) => {
      target.classList.add("is-visible")
      observer.unobserve(target)
    })
  }, { rootMargin: "0px 0px -8% 0px" })
  sections.forEach((section) => observer.observe(section))
}

document.addEventListener("click", ({ target }) => {
  const link = target.closest("a[data-track]")
  if (link) track(link.dataset.track, { placement: link.dataset.placement ?? "" })
})

setUpReveal()
setUpConsent()
if (config.pageEvent) track(config.pageEvent)
