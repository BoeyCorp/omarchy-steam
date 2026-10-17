.pragma library

function sortApps(apps, sortBy) {
  var list = (apps || []).slice()
  if (sortBy === "name") {
    list.sort(function(a, b) { return a.name.toLowerCase().localeCompare(b.name.toLowerCase()) })
  } else {
    // Most recently played first; never-played apps fall back to name order.
    list.sort(function(a, b) {
      if (b.lastPlayed !== a.lastPlayed) return b.lastPlayed - a.lastPlayed
      return a.name.toLowerCase().localeCompare(b.name.toLowerCase())
    })
  }
  return list
}

function sizeText(bytes) {
  if (!bytes || bytes <= 0) return ""
  var units = ["B", "KB", "MB", "GB", "TB"]
  var value = bytes
  var unit = 0
  while (value >= 1024 && unit < units.length - 1) { value /= 1024; unit++ }
  return (value >= 100 || unit === 0 ? Math.round(value) : value.toFixed(1)) + " " + units[unit]
}

function playedText(epochSec) {
  if (!epochSec || epochSec <= 0) return "Never played"
  var diff = Math.max(0, Date.now() / 1000 - epochSec)
  if (diff < 3600) return "Played just now"
  if (diff < 86400) return "Played " + Math.floor(diff / 3600) + "h ago"
  var days = Math.floor(diff / 86400)
  if (days === 1) return "Played yesterday"
  if (days < 30) return "Played " + days + " days ago"
  return "Played " + Qt.formatDate(new Date(epochSec * 1000), "d MMM yyyy")
}

function appMeta(app) {
  if (!app) return ""
  var parts = [playedText(app.lastPlayed)]
  var size = sizeText(app.sizeOnDisk)
  if (size !== "") parts.push(size)
  if (app.updateRequired) parts.push("Update pending")
  return parts.join(" · ")
}
