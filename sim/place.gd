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
var food := 0                # meals in the store of a shop, the greenhouse or the station
var beds: Array = []         # greenhouse: [days watered, last day] for each bed
var bare_day := 0            # when empty shelves are next worth telling
var papers := {}             # {ed, n}: copies of the newspaper on the counter
var notices: Array = []     # newspaper: crimes the police want witnesses for, for the next edition
var old_papers := 0          # newspaper: unsold copies that came back, in a pile
var sheets := 0              # newspaper: paper beside the press
var ads: Array = []         # newspaper: shops that have paid for the next edition
var loan := {}               # {to (bank), left, rate (a week), ev}: what the owner borrowed to build it up again
var pantry := 0              # meals in a home
var loss_ev := -1            # the last crime that emptied the till
var unfound := -1            # a break-in nobody has noticed yet
var short_day := 0           # when a thin pay packet is next worth telling
var short_ev := -1           # the last thin payday people heard of
var missed_pay := 0
var forced := false          # lock broken
var wear := {}               # hours of use on the boiler and the pipes
var fitted := {}             # the item that is the boiler valve or pipe in use
var broken := {}             # {what, ev, bill, part}: heating or pipes that need fixing
