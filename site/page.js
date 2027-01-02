// The page works without any of this: the links lead to the newest version by themselves.
"use strict"
const words = document.documentElement.lang === "ru"
	? {size: (mb) => `${mb} МБ`, version: (v) => `Последняя версия: ${v}`, stop: "Остановить видео", play: "Включить видео"}
	: {size: (mb) => `${mb} MB`, version: (v) => `Newest version: ${v}`, stop: "Stop the video", play: "Play the video"}

// Which system is this? A phone or a tablet plays nothing, and an iPad says it is a Mac.
const agent = navigator.userAgent
const pocket = /Android|iPhone|iPad|iPod|Mobile/.test(agent) || (/Macintosh/.test(agent) && navigator.maxTouchPoints > 1)
const system = pocket ? "" : /Windows/.test(agent) ? "windows" : /Macintosh/.test(agent) ? "mac" : /Linux|X11/.test(agent) && !/CrOS/.test(agent) ? "linux" : ""
const mine = document.querySelector(`[data-system="${system}"]`)
if (mine) {
	document.querySelector(".systems").classList.remove("unknown")
	mine.classList.add("yours")
}
document.querySelector(".pocket").hidden = !pocket

// How large each file is and the number of the version, if GitHub answers
fetch("https://api.github.com/repos/Snivik/bokom-online/releases/latest", {headers: {Accept: "application/vnd.github+json"}})
	.then((answer) => answer.ok ? answer.json() : Promise.reject(answer.status))
	.then((release) => {
		for (const link of document.querySelectorAll(".systems a, .server")) {
			const file = release.assets?.find((one) => one.name === link.href.split("/").pop())
			if (!(file?.size > 0)) continue
			const size = document.createElement("span")
			size.className = "size"
			size.textContent = words.size(Math.max(1, Math.round(file.size / 1e6)))
			if (link.dataset.system) link.querySelector("small").append(", ", size)
			else link.querySelector("b").append(", ", size) // its small print is a sentence
		}
		const version = String(release.tag_name).replace(/^v/, "")
		if (!/^\d+(\.\d+)+$/.test(version)) return
		const place = document.querySelector(".version")
		place.textContent = words.version(version)
		place.hidden = false
	})
	.catch(() => {})

// The film: not for those who want little motion or little data, and it can be stopped
const film = document.querySelector("video"), knob = document.querySelector(".stop")
const calm = matchMedia("(prefers-reduced-motion: reduce)").matches || matchMedia("(prefers-reduced-data: reduce)").matches || navigator.connection?.saveData
function load() {
	if (film.firstChild) return
	const size = Math.min(innerWidth, innerHeight) * Math.min(devicePixelRatio, 2) > 800 && innerWidth > 800 ? "big" : "small"
	for (const [end, type] of [["webm", 'video/webm; codecs="av01.0.08M.08"'], ["mp4", "video/mp4"]]) {
		const source = document.createElement("source")
		source.src = `${film.dataset.from}${size}.${end}`
		source.type = type
		film.append(source)
	}
	film.lastChild.addEventListener("error", () => knob.hidden = true) // no film: the still stays
}
function show() {
	knob.textContent = film.paused ? words.play : words.stop
}
film.addEventListener("playing", () => { film.classList.add("runs"); show() })
film.addEventListener("pause", show)
knob.addEventListener("click", () => { load(); film.paused ? film.play().catch(() => {}) : film.pause() })
knob.hidden = false
show()
if (!calm) {
	load()
	film.play().catch(show) // a browser may refuse, to save the battery
}
