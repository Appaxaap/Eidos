import QtQuick
import Quickshell
import Quickshell.Io

// Today's weather for the city typed in Settings, from Open-Meteo (no account).
// Only the city name is sent. Nothing is asked unless the setting is on.
Scope {
    id: root
    required property var prefs
    readonly property bool enabled: prefs.values.weather && city !== ""
    readonly property string city: prefs.values.weatherCity.trim()
    readonly property bool fahrenheit: prefs.values.weatherFahrenheit

    property bool ready: false
    property real celsius: 0
    property int code: 0
    property bool day: true
    property string place: ""
    property string problem: ""   // shown in Settings when the city was not found
    // The next seven days, today first: { date, code, max, min } in Celsius.
    property var forecast: []
    // The forecast in the chosen unit, ready to show.
    readonly property var days: forecast.map(d => ({
        date: d.date,
        name: d.today ? "Today" : Qt.formatDate(d.date, "ddd"),
        kind: describe(d.code, true),
        high: Math.round(fahrenheit ? d.max * 9 / 5 + 32 : d.max),
        low: Math.round(fahrenheit ? d.min * 9 / 5 + 32 : d.min)
    }))

    readonly property int degrees: Math.round(fahrenheit ? celsius * 9 / 5 + 32 : celsius)
    readonly property string unit: fahrenheit ? "°F" : "°C"
    readonly property var kind: describe(code, day)

    // WMO weather codes, as Open-Meteo gives them.
    function describe(c, isDay) {
        if (c === 0) return isDay ? { icon: "wb_sunny", text: "Clear" } : { icon: "bedtime", text: "Clear" }
        if (c <= 2) return { icon: "partly_cloudy_day", text: "Partly cloudy" }
        if (c === 3) return { icon: "cloud", text: "Cloudy" }
        if (c === 45 || c === 48) return { icon: "foggy", text: "Fog" }
        if (c >= 51 && c <= 67) return { icon: "rainy", text: c <= 57 ? "Drizzle" : "Rain" }
        if ((c >= 71 && c <= 77) || c === 85 || c === 86) return { icon: "snowflake", text: "Snow" }
        if (c >= 80 && c <= 82) return { icon: "rainy", text: "Showers" }
        if (c >= 95) return { icon: "thunderstorm", text: "Thunderstorm" }
        return { icon: "cloud", text: "Cloudy" }
    }

    function get(url, done) {
        const request = new XMLHttpRequest()
        request.onreadystatechange = () => {
            if (request.readyState !== XMLHttpRequest.DONE) return
            let data = null
            try { data = JSON.parse(request.responseText) } catch (e) {}
            done(request.status === 200 ? data : null)
        }
        request.open("GET", url)
        request.send()
    }

    // Each round of asking has a number; answers to an earlier one are ignored.
    // A request can get stuck without ever failing, so a clock of our own ends
    // the round, and it is tried again like any other failure.
    property int round: 0
    Timer { id: stuck; interval: 15000; onTriggered: root.failed("an answer") }

    function refresh() {
        const asked = ++round
        stuck.stop()
        if (!enabled) { ready = false; problem = ""; return }
        stuck.restart()
        get("https://geocoding-api.open-meteo.com/v1/search?count=1&language=en&name=" + encodeURIComponent(city), found => {
            if (asked !== root.round) return
            if (!found) { root.failed("the city search"); return }
            if (!found.results || found.results.length === 0) { stuck.stop(); root.ready = false; root.problem = "No city called that was found."; return }
            const hit = found.results[0]
            get("https://api.open-meteo.com/v1/forecast?current=temperature_2m,weather_code,is_day&daily=weather_code,temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=7&latitude=" + hit.latitude + "&longitude=" + hit.longitude, now => {
                if (asked !== root.round) return
                if (!now || !now.current) { root.failed("the forecast"); return }
                stuck.stop()
                root.celsius = now.current.temperature_2m
                root.code = now.current.weather_code
                root.day = now.current.is_day === 1
                root.place = hit.name
                const daily = now.daily
                root.forecast = daily && daily.time ? daily.time.map((t, i) => ({
                    date: new Date(t + "T12:00:00"),
                    today: i === 0,
                    code: daily.weather_code[i],
                    max: daily.temperature_2m_max[i],
                    min: daily.temperature_2m_min[i]
                })) : []
                root.problem = ""
                root.ready = true
                root.tries = 0
                root.save()
            })
        })
    }

    // Not reached (often right after login, before the network is up): try
    // again soon, then less often, rather than waiting the half hour.
    property int tries: 0
    function failed(what) {
        round++
        stuck.stop()
        tries++
        retry.interval = Math.min(300000, 5000 * Math.pow(2, tries - 1))
        console.info("[weather] could not get " + what + "; trying again in " + Math.round(retry.interval / 1000) + " s")
        if (!ready) problem = "Could not reach the weather service. Trying again…"
        retry.restart()
    }
    Timer { id: retry; onTriggered: root.refresh() }

    // The last forecast is kept, so after a restart it shows at once while a
    // fresh one comes.
    FileView {
        id: cache
        path: Quickshell.statePath("weather.json")
        printErrors: false
        onLoaded: { root.saved = text(); root.restore() }
    }
    // Tried again once the settings are in: they may load after this file.
    property string saved: ""
    function save() {
        cache.setText(JSON.stringify({ city: city, celsius: celsius, code: code, day: day, place: place,
            forecast: forecast.map(d => ({ date: d.date.getTime(), today: d.today, code: d.code, max: d.max, min: d.min })) }))
    }
    function restore() {
        if (ready || !enabled || root.saved === "") return
        let saved = null
        try { saved = JSON.parse(root.saved) } catch (e) { return }
        if (!saved || saved.city !== city || !saved.forecast) return
        const today = new Date(); today.setHours(0, 0, 0, 0)
        // Only days from today on; "Today" is whichever is today now.
        const days = saved.forecast.map(d => ({ date: new Date(d.date), code: d.code, max: d.max, min: d.min }))
            .filter(d => d.date >= today)
        if (days.length === 0) return
        days.forEach(d => d.today = d.date.toDateString() === today.toDateString())
        celsius = saved.celsius; code = saved.code; day = saved.day; place = saved.place
        forecast = days
        ready = true
    }

    onCityChanged: { ready = false; restore(); wait.restart() }      // waits, so not on every key
    onEnabledChanged: { restore(); wait.restart() }
    Component.onCompleted: wait.restart()
    Timer { id: wait; interval: 900; onTriggered: { root.tries = 0; retry.stop(); root.refresh() } }
    Timer { interval: 1800000; running: root.enabled; repeat: true; onTriggered: root.refresh() }
}
