class_name Job
extends RefCounted
## The player's current job. Levels are 1-based (1 = entry level).

## Ways to work, kept until changed (see CareerSystem.STYLES). Politics needs a boss.
const COAST := "coast"
const STEADY := "steady"
const ALL_IN := "all_in"
const POLITICS := "politics"
const NEVER := -100

var career_id: String = ""
var level: int = 1
var performance: int = 50  # 0–100
var years_in_level: int = 0
var employer: String = ""  # company on the market (see Employer), "" = another one
var salary: int = 0  # gross per year, including the fit bonus
var style: String = STEADY
var style_years: int = 0  # full years with this style
var started_age: int = NEVER  # player's age when hired
## Ages of the last raise talk and the last job offer.
var asked_age: int = NEVER
var offer_age: int = NEVER
var crew: bool = false  # the boss and coworkers have been made (see Crew)
var contender: int = 0  # person id of the coworker after my next promotion, 0 = nobody
## Another company wants me: the next raise talk goes better. Until the year ends.
var leverage: bool = false
## What changed at work this year: {"text", "person": id}, or {}.
var news: Dictionary = {}
## A promotion race or job offer waiting for my answer (see Advancement), or {}.
var race: Dictionary = {}
var offer: Dictionary = {}


func add_performance(delta: int) -> void:
	performance = clampi(performance + delta, 0, 100)


func to_dict() -> Dictionary:
	return {
		"career_id": career_id,
		"level": level,
		"performance": performance,
		"years_in_level": years_in_level,
		"salary": salary,
		"employer": employer,
		"style": style,
		"style_years": style_years,
		"started_age": started_age,
		"asked_age": asked_age,
		"offer_age": offer_age,
		"crew": crew,
		"contender": contender,
		"leverage": leverage,
		"news": news.duplicate(),
		"race": race.duplicate(),
		"offer": offer.duplicate(),
	}


static func from_dict(d: Dictionary) -> Job:
	var j := Job.new()
	j.career_id = String(d.get("career_id", ""))
	j.level = int(d.get("level", 1))
	j.performance = int(d.get("performance", 50))
	j.years_in_level = int(d.get("years_in_level", 0))
	j.salary = int(d.get("salary", 0))
	j.employer = String(d.get("employer", ""))
	# Added without a save version bump: older jobs get their people when the life is loaded.
	j.style = String(d.get("style", STEADY))
	j.style_years = int(d.get("style_years", 0))
	j.started_age = int(d.get("started_age", NEVER))
	j.asked_age = int(d.get("asked_age", NEVER))
	j.offer_age = int(d.get("offer_age", NEVER))
	j.crew = bool(d.get("crew", false))
	j.contender = int(d.get("contender", 0))
	j.leverage = bool(d.get("leverage", false))
	var saved_news: Dictionary = d.get("news", {})
	if not saved_news.is_empty():
		j.news = {"text": String(saved_news["text"]), "person": int(saved_news["person"])}
	var saved_race: Dictionary = d.get("race", {})
	if not saved_race.is_empty():
		j.race = {"score": int(saved_race["score"]), "line": String(saved_race["line"])}
	var saved_offer: Dictionary = d.get("offer", {})
	if not saved_offer.is_empty():
		j.offer = saved_offer.duplicate()
		for key: String in ["level", "salary"]:
			j.offer[key] = int(saved_offer[key])
	return j
