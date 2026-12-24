class_name Palettes
extends RefCounted
## One palette per district theme. Special buildings keep the same colours everywhere, so you learn to spot them.

const THEME := {
	port = {walls = ["#d9805f", "#e8c08a", "#7fa8a6", "#c9d3cf", "#b85c4c", "#8fb0c4"], roofs = ["#6d4a48", "#4e5f70", "#8a4b3c"],
		trim = "#f4ead6", leaf = ["#5f9a62", "#79ad5c", "#4c8a6a"], ground = "#8fae72", sky = "#a9d3e2"},
	lab_boom = {walls = ["#e9edf0", "#b9d5dc", "#8fb8c9", "#f0d9c0", "#a5a9c9", "#d6e3cf"], roofs = ["#4d5b72", "#5e7f8f", "#6b6f94"],
		trim = "#ffffff", leaf = ["#4fa88a", "#6fc08f", "#3f9184"], ground = "#86b894", sky = "#b9d9ea"},
	old_town = {walls = ["#b5563f", "#d39a5b", "#e3c9a0", "#a7674a", "#c7826a", "#8c8f78"], roofs = ["#5a3c3a", "#7a3f34", "#464a55"],
		trim = "#f3e3c3", leaf = ["#c98a3a", "#d8a545", "#8d9a4a"], ground = "#a3a866", sky = "#e6cfae"},
}
const ROAD := Color("#4a4e59")
const WALKWAY := Color("#c9c4b8")
const ALLEY := Color("#8d8a86")
const PAINT := Color("#efe9d8")
const GLASS := Color("#3d5a73")
const DARK := Color("#2b2a30")
const STEEL := Color("#7b8594")
const CONCRETE := Color("#aaa59b")
const POLICE := Color("#2f5fb3")
const GOLD := Color("#f0bf3f")
const NEON := Color("#ff4f8b")
const AWNINGS := ["#d64545", "#2f8f83", "#e59a2f", "#5b62b5", "#4f9a4f"]
