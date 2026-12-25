extends RefCounted
## A building. Its geometry lives in BlockMap; this is what goes on inside.

var id := 0
var kind := ""
var name := ""
var address := ""
var owner := -1
var cash := 0
var open := 0
var close := 0
var alarm := false
var door := Vector2i.ZERO
var front := Vector2i.ZERO
var counter := Vector2i.ZERO
var safe := Vector2i.ZERO
var pantry := 0              # meals in a home
var loss_ev := -1            # the last crime that emptied the till
var unfound := -1            # a break-in nobody has noticed yet
var short_day := 0           # when a thin pay packet is next worth telling
var missed_pay := 0
var forced := false          # lock broken
var wear := {}               # hours of use on the boiler and the pipes
var broken := {}             # {what, ev, bill, part}: heating or pipes that need fixing
