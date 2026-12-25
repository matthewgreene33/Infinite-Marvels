extends RefCounted
## One resident. Holds ids, never object references, so the world can be saved as it is.

var id := 0
var name := ""
var pro := 0                 # 0 she, 1 he, 2 they
var age := 30
# Traits, 0 to 1
var honesty := 0.5
var nerve := 0.5
var greed := 0.5
var temper := 0.5
var loyalty := 0.5
var sharp := 0.5
# Looks: what a witness can describe
var height := "average"
var build := "medium"
var coat := "grey"
# Life
var cash := 0
var home := -1
var job := -1                # place id, -1 for none
var role := ""
var shift := Vector2i.ZERO   # start and end hour; end may pass midnight
var days_off: Array = []
var wage := 0
var hunger := 20.0
var energy := 90.0
var fun := 60.0
var injury := 0.0
var hurt_ev := -1            # the event that caused the injury
var settled := 0             # tick when needs were last brought up to date
var rel := {}                # person id -> warmth, -100 to 100
var grudges: Array = []      # {who, ev, heat, done}
var beliefs: Array = []      # {ev, crime, who, looks, sure, source, near}
var status := "free"         # free, held, jailed, dead
var record := 0
var release_day := -1
var quiet_until := 0         # no new crimes before this day
var windfall := -1           # the event that put stolen money in their pocket
var lost_job_ev := -1
# What they are doing right now
var pos := Vector2i.ZERO
var path: Array = []
var act := {}
var next := 0                # tick when they next need attention
var last_done := 0
var plan := -1
var errand_day := -1
var trail: Array = []        # [tick, place] each time they change place
var low_since := -1          # tick when they became exhausted
var hidden := false          # face covered
var slot := -1               # index into world.slots, the job they hold
var worked := 0              # ticks worked since the last payday
var extra_day := -1          # working on a day off to earn more
var eyed := -1               # the event where they noticed a fat till
var warned := {}             # plan id -> event, for people who were asked to join and said no
var arrest_ev := -1
var began := ""              # what they did for a living when the story opened
var dirty := 0               # how much of their cash is stolen money
var persona := -1            # index into world.personas; the mask is a separate thing from the person
var bank_no_day := -99
var marks: Array = []        # wounds that change what they can do: {part, ev, until}
var died_ev := -1
var found := false           # somebody knows they are dead
var buried := -1             # the day of the funeral
var said_no := {}            # person id -> the day they last refused a loan
var dread := {}              # {place, day}: somewhere a dream told them not to go
var conscience := {}         # {case, ev}: something they have to own up to
var car := -1                # index into world.cars
var late_ev := -1            # what made them late for work today
var behind := [-9, -1]       # the day and event they were last known to miss a payment
var bad_debt := -1            # the event of a debt they never paid; banks remember
var treat_day := 0            # when they will next feel like buying something
var bank_day := -1           # the last day they went to pay in or take out
var saved := 0               # what the bank owes them
var scraps := 0              # fights they have been in; experience counts
