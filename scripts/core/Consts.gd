extends Node
# Global tunables for VOIDSHIFT. Autoloaded as "Consts".
# Keeping every gameplay number here means systems can be retuned without
# touching logic, and tests can read the same values the game runs with.

const GAME_TITLE := "VOIDSHIFT"
const COMPANY_NAME := "VOIDSHIFT SALVAGE"

# --- world scale ---
const CELL := 4.0          # metres per facility grid cell
const WALL_H := 3.3        # facility wall height
const WALL_T := 0.35       # wall thickness

# --- player ---
const PLAYER_HEIGHT := 1.75
const CROUCH_HEIGHT := 1.05
const PLAYER_RADIUS := 0.38
const WALK_SPEED := 3.5
const SPRINT_SPEED := 6.1
const CROUCH_SPEED := 1.7
const ACCEL_GROUND := 12.0
const ACCEL_AIR := 3.0
const JUMP_VELOCITY := 4.4
const GRAVITY := 17.0
const MAX_STAMINA := 100.0
const STAMINA_DRAIN := 17.0     # per second sprinting
const STAMINA_REGEN := 12.0     # per second resting
const STAMINA_RECOVER_DELAY := 1.1
const MAX_HEALTH := 100.0
const PLAYER_MASS := 78.0       # kg, used for weight penalty maths
const CARRY_PENALTY_PER_KG := 0.055   # fraction of walk speed lost per kg held

# --- interaction ---
const INTERACT_RANGE := 2.6
const DROP_IMPULSE := 2.4

# --- flashlight ---
const FLASHLIGHT_MAX_BATTERY := 100.0
const FLASHLIGHT_DRAIN := 1.35        # % per second
const FLASHLIGHT_RANGE := 22.0
const FLASHLIGHT_ANGLE := 26.0
const BATTERY_ITEM_CHARGE := 65.0

# --- economy ---
const STARTING_CREDITS := 55
const STARTING_QUOTA := 130
const QUOTA_GROWTH := 1.34       # quota multiplier per completed cycle
const DAYS_PER_CYCLE := 3
const QUOTA_GRACE_CREDITS := 18  # credits for meeting a quota on the last day
const DEATH_PENALTY := 0.0

# --- world streaming / performance ---
const AI_TICK_INTERVAL := 0.1     # monsters think 10x per second, not 60
const MAX_SCRAP_PER_FACILITY := 26
const MAX_MONSTERS := 4

# --- input map ---
var KEYS = {
	"move_forward": KEY_W,
	"move_back": KEY_S,
	"move_left": KEY_A,
	"move_right": KEY_D,
	"sprint": KEY_SHIFT,
	"crouch": KEY_CONTROL,
	"jump": KEY_SPACE,
	"interact": KEY_E,
	"drop": KEY_Q,
	"flashlight": KEY_F,
	"pause": KEY_ESCAPE,
	"scan": KEY_TAB,
}
