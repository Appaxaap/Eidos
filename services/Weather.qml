import QtQuick
import Quickshell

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

    function refresh() {
        if (!enabled) { ready = false; problem = ""; return }
        const asked = city
        get("https://geocoding-api.open-meteo.com/v1/search?count=1&language=en&name=" + encodeURIComponent(asked), found => {
            if (asked !== root.city) return   // typed on since
            if (!found) { root.problem = "Could not reach the weather service."; return }
            if (!found.results || found.results.length === 0) { root.ready = false; root.problem = "No city called that was found."; return }
            const hit = found.results[0]
            get("https://api.open-meteo.com/v1/forecast?current=temperature_2m,weather_code,is_day&latitude=" + hit.latitude + "&longitude=" + hit.longitude, now => {
                if (asked !== root.city) return
                if (!now || !now.current) { root.problem = "Could not reach the weather service."; return }
                root.celsius = now.current.temperature_2m
                root.code = now.current.weather_code
                root.day = now.current.is_day === 1
                root.place = hit.name
                root.problem = ""
                root.ready = true
            })
        })
    }

    onCityChanged: wait.restart()      // waits, so not on every key
    onEnabledChanged: wait.restart()
    Component.onCompleted: wait.restart()
    Timer { id: wait; interval: 900; onTriggered: root.refresh() }
    Timer { interval: 1800000; running: root.enabled; repeat: true; onTriggered: root.refresh() }
}
