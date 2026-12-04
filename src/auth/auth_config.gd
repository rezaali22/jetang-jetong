## Rules, roster, links and timing for the account screens (age check,
## sign-in, profile). Values live in res://assets/data/auth_config.tres so
## they can be tuned without touching code. Player-facing text lives in
## res://assets/data/auth_strings.csv (Indonesian and English).
class_name AuthConfig
extends Resource

@export_group("Age")
## Below this age: guest play only, no account (no personal data leaves the
## phone). 0 = nobody is held back: since 2026-12-03 every age signs in with
## Google (sign-in is required). Confirm with legal advice before release.
@export var child_age: int = 0
## From [member child_age] up to below this age, making an account needs the
## "my parent or guardian allows it" tick. UU PDP treats under 18 as a child.
@export var adult_age: int = 18
## How far back the birth-year picker goes.
@export var oldest_age: int = 96

@export_group("Fields")
@export var nickname_min: int = 3
@export var nickname_max: int = 16
## The unique @username: lower-case letters, digits and _ only.
@export var username_min: int = 3
@export var username_max: int = 16
## Digits a @username must contain ("reza_27"). Keep in step with the
## database's profiles_username_format constraint.
@export var username_min_digits: int = 2
## Usernames nobody can take (staff, brand, system words).
@export var reserved_usernames: PackedStringArray = PackedStringArray(["admin", "moderator", "jetangjetong", "jetang_jetong", "rahcreatives", "support", "official"])
@export var password_min: int = 8
## Lower-case words a nickname may not contain.
@export var blocked_words: PackedStringArray = PackedStringArray()
## Common e-mail domain typos and their fixes ("gmial.com" -> "gmail.com").
@export var email_domain_fixes: Dictionary = {}

@export_group("Nickname dice")
## The dice joins one word from each list ("Bang" + "Gorengan").
@export var nickname_firsts: PackedStringArray = PackedStringArray()
@export var nickname_seconds: PackedStringArray = PackedStringArray()

@export_group("Roster")
## Character ids, in picker order.
@export var character_ids: PackedStringArray = PackedStringArray()
## Sticker for each id, same order as [member character_ids].
@export var character_textures: Array[Texture2D] = []
## Fraction of each sticker's height shown in the big spotlight (from the
## top). Ids not listed use [member spotlight_crop_default].
@export var spotlight_crop: Dictionary = {}
@export var spotlight_crop_default: float = 0.62
## Who talks in the speech bubble before a character is picked.
@export var speaker_id: String = "anak_peci"

@export_group("Links")
## Opened from the consent line. Empty: the link says the page is not ready.
@export var terms_url: String = ""
@export var privacy_url: String = ""
## Scene opened once the player is signed in. Empty: show the account panel.
@export_file("*.tscn") var next_scene_path: String = ""

@export_group("Timing")
## Card content swap between steps.
@export var swap_seconds: float = 0.3
## Pause after a year is tapped, so a slip can still be corrected.
@export var year_confirm_seconds: float = 0.5
@export var celebrate_seconds: float = 2.6
@export var welcome_back_seconds: float = 1.6

@export_group("Supabase")
## Project URL and publishable key (Project Settings > API). Both ship inside
## the app by design; the database's row-level security is what guards data.
## Never put the service-role / secret key here.
@export var supabase_url: String = ""
@export var supabase_publishable_key: String = ""
## Google Cloud OAuth client of type "Web application". Credential Manager
## asks for an ID token addressed to it, and Supabase accepts that client.
@export var google_web_client_id: String = ""
@export var http_timeout_seconds: float = 15.0
## Off the phone, Google's page opens in the browser and comes back to
## http://localhost:<port>/auth/callback. That exact address must be in
## Supabase > Authentication > URL Configuration > Redirect URLs.
@export var desktop_oauth_port: int = 47615
## How long the game waits for the browser before giving up.
@export var desktop_oauth_timeout_seconds: float = 180.0

@export_group("One device")
## One device per account: signing in on another device signs this one out
## with an alert ([DeviceGuard]). The server has its own switch,
## game_rules.single_device (supabase/migrations/20261203060000_single_device.sql).
@export var single_device: bool = true
## How often an open game asks the server whether it is still the
## account's device. It also asks when the app comes back to the front.
@export_range(5.0, 300.0) var device_check_seconds: float = 20.0
## The first check after launch waits this long, so it does not race the
## launch's own token refresh.
@export_range(0.0, 30.0) var device_check_first_delay: float = 4.0

@export_group("Mock service")
## True: use [MockAuthService] (no real Google, no server), for screenshots
## and offline UI work only. Off: every sign-in is real Google.
@export var use_mock: bool = false
## Fake network delay for every call.
@export var mock_delay_seconds: float = 0.9
## A reserved example domain, so no real person's address is shown.
@export var mock_google_email: String = "pemain.uji@example.com"
@export var mock_google_name: String = "Dimas Pratama"


## The sticker for [param id], or null.
func texture_for(id: String) -> Texture2D:
	var i := character_ids.find(id)
	return character_textures[i] if i >= 0 and i < character_textures.size() else null


## Fraction of [param id]'s sticker shown in the spotlight.
func crop_for(id: String) -> float:
	return float(spotlight_crop.get(id, spotlight_crop_default))
