## Pure rules behind the account forms: age bands, field checks, the
## nickname dice. No nodes and no I/O, so every function can be unit tested.
##
## Every check returns "" when the value is fine, otherwise the translation
## key of the message to show.
##
## Example:
##   var err := AuthRules.validate_email(" budi@gmail.com ")   # ""
##   var band := AuthRules.age_band(2012, 2026, 13, 18)         # TEEN
class_name AuthRules
extends RefCounted

enum AgeBand { CHILD, TEEN, ADULT }

const EMAIL_PATTERN := "^[^@\\s]+@[^@\\s]+\\.[^@\\s.]{2,}$"
const NICKNAME_PATTERN := "^[\\p{L}\\p{N} ._]+$"
const USERNAME_PATTERN := "^[a-z0-9_]+$"
## Accented letters and their plain form, for usernames made from names.
const ACCENT_FOLD := {
	"à": "a", "á": "a", "â": "a", "ã": "a", "ä": "a", "å": "a",
	"è": "e", "é": "e", "ê": "e", "ë": "e",
	"ì": "i", "í": "i", "î": "i", "ï": "i",
	"ò": "o", "ó": "o", "ô": "o", "õ": "o", "ö": "o",
	"ù": "u", "ú": "u", "û": "u", "ü": "u",
	"ñ": "n", "ç": "c", "ý": "y", "ÿ": "y",
}

static var _email_re: RegEx
static var _nick_re: RegEx
static var _user_re: RegEx


## Age band from a birth year only. The birthday may not have come yet this
## year, so the younger possible age is used: born in 2013, checked in 2026,
## counts as 12.
static func age_band(birth_year: int, this_year: int, child_age: int, adult_age: int) -> AgeBand:
	var age := this_year - birth_year - 1
	if age < child_age:
		return AgeBand.CHILD
	if age < adult_age:
		return AgeBand.TEEN
	return AgeBand.ADULT


## Decades offered by the birth-year picker, oldest first (1930, ..., 2020).
static func decades(this_year: int, oldest_age: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var d := floori(float(this_year - oldest_age) / 10.0) * 10
	while d <= this_year:
		out.append(d)
		d += 10
	return out


## Years of [param decade] that can be picked: none in the future and none
## older than [param oldest_age].
static func years_in_decade(decade: int, this_year: int, oldest_age: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for y in range(decade, decade + 10):
		if y <= this_year and y >= this_year - oldest_age:
			out.append(y)
	return out


## Trims and lower-cases an e-mail address.
static func clean_email(email: String) -> String:
	return email.strip_edges().to_lower()


static func validate_email(email: String) -> String:
	var e := clean_email(email)
	if e.is_empty():
		return "AUTH_ERR_EMAIL_EMPTY"
	if _email_re == null:
		_email_re = RegEx.create_from_string(EMAIL_PATTERN)
	if _email_re.search(e) == null:
		return "AUTH_ERR_EMAIL_FORMAT"
	return ""


## The address with a known domain typo fixed, or "" when there is nothing
## to suggest. [param fixes] maps typo domain to correct domain.
static func suggest_email(email: String, fixes: Dictionary) -> String:
	var e := clean_email(email)
	var at := e.rfind("@")
	if at <= 0:
		return ""
	var domain := e.substr(at + 1)
	if fixes.has(domain):
		return e.substr(0, at + 1) + String(fixes[domain])
	return ""


static func validate_password(password: String, min_length: int) -> String:
	if password.length() < min_length:
		return "AUTH_ERR_PASSWORD_SHORT"
	return ""


## 0 = too short, 1 = weak, 2 = okay, 3 = strong. Length counts most;
## mixing letters, digits and symbols adds one step.
static func password_strength(password: String, min_length: int) -> int:
	if password.length() < min_length:
		return 0
	var score := 1
	if password.length() >= 12:
		score += 1
	var classes := 0
	var has := [false, false, false, false]
	for ch in password:
		var code := ch.unicode_at(0)
		if ch >= "a" and ch <= "z":
			has[0] = true
		elif ch >= "A" and ch <= "Z":
			has[1] = true
		elif ch >= "0" and ch <= "9":
			has[2] = true
		elif code > 32:
			has[3] = true
	for h in has:
		if h:
			classes += 1
	if classes >= 3:
		score += 1
	return mini(score, 3)


## Trims a nickname and folds runs of spaces into one.
static func clean_nickname(raw: String) -> String:
	var parts := raw.strip_edges().split(" ", false)
	return " ".join(parts)


static func validate_nickname(nickname: String, min_length: int, max_length: int,
		blocked: PackedStringArray) -> String:
	var n := clean_nickname(nickname)
	if n.length() < min_length:
		return "AUTH_ERR_NICK_SHORT"
	if n.length() > max_length:
		return "AUTH_ERR_NICK_LONG"
	if _nick_re == null:
		_nick_re = RegEx.create_from_string(NICKNAME_PATTERN)
	if _nick_re.search(n) == null:
		return "AUTH_ERR_NICK_CHARS"
	var lower := n.to_lower().replace(" ", "").replace(".", "").replace("_", "")
	for word in blocked:
		if not word.is_empty() and lower.contains(word):
			return "AUTH_ERR_NICK_BLOCKED"
	return ""


## Checks a @username: "" when fine, else the translation key of the
## problem. Lower-case letters, digits and _ only, with at least
## [param min_digits] digits; [param blocked] words may not appear in it.
## The database enforces the same rules (supabase/migrations).
static func validate_username(username: String, min_length: int, max_length: int,
		blocked: PackedStringArray, min_digits: int = 0) -> String:
	if username.is_empty():
		return "UI_ACC_ERR_USER_REQUIRED"
	if username.length() < min_length:
		return "UI_ACC_ERR_USER_SHORT"
	if username.length() > max_length:
		return "UI_ACC_ERR_USER_LONG"
	if _user_re == null:
		_user_re = RegEx.create_from_string(USERNAME_PATTERN)
	if _user_re.search(username) == null:
		return "UI_ACC_ERR_USER_CHARS"
	if count_digits(username) < min_digits:
		return "UI_ACC_ERR_USER_DIGITS"
	var bare := username.replace("_", "")
	for word in blocked:
		if not word.is_empty() and bare.contains(word):
			return "UI_ACC_ERR_USER_BLOCKED"
	return ""


## An e-mail with most of the name hidden: "pemain.uji@example.com" ->
## "pe•••@example.com". Shown where others might glance at the screen.
static func mask_email(email: String) -> String:
	var at := email.find("@")
	if at <= 0:
		return email
	return "%s•••%s" % [email.substr(0, mini(2, at)), email.substr(at)]


## The first word of a full name, cut to [param max_length]; used to
## pre-fill the nickname from the Google or Apple account name.
static func nickname_from_name(full_name: String, max_length: int) -> String:
	var first := clean_nickname(full_name).get_slice(" ", 0)
	return first.substr(0, max_length)


## The display name for a new Google account: the whole Google name when it
## fits and passes [method validate_nickname], else its first word, else ""
## (the caller then rolls the dice).
static func nickname_from_google(full_name: String, min_length: int, max_length: int,
		blocked: PackedStringArray) -> String:
	for candidate in [clean_nickname(full_name), nickname_from_name(full_name, max_length)]:
		if validate_nickname(candidate, min_length, max_length, blocked).is_empty():
			return candidate
	return ""


## A @username made from a name, or failing that the e-mail's first part,
## always ending in random digits: "Reza Ali" -> "reza_ali_27". Attempts 0-9
## use 2 digits, 10-19 use 3, then 4, for when a name is taken. Never
## blocked or reserved ("pemain_xx" when nothing usable is left). Same rule
## as the database's public.make_username(), which makes the real ones.
static func suggest_username(full_name: String, email: String, attempt: int, rng: RandomNumberGenerator,
		min_length: int, max_length: int, blocked: PackedStringArray, reserved: PackedStringArray) -> String:
	var base := username_base(full_name).substr(0, max_length).trim_suffix("_")
	if base.length() < min_length:
		base = username_base(email.get_slice("@", 0)).substr(0, max_length).trim_suffix("_")
	if base.length() < min_length or base in reserved \
			or not validate_username(base, min_length, max_length, blocked).is_empty():
		base = "pemain"
	var width := 2 if attempt < 10 else (3 if attempt < 20 else 4)
	var digits := str(rng.randi_range(0, int(pow(10, width)) - 1)).pad_zeros(width)
	return "%s_%s" % [base.substr(0, max_length - width - 1).trim_suffix("_"), digits]


static func count_digits(text: String) -> int:
	var n := 0
	for ch in text:
		if ch >= "0" and ch <= "9":
			n += 1
	return n


## [param text] as username characters: lower-case a-z and 0-9 kept, common
## accents folded ("é" -> "e"), every run of anything else one _, none at
## either end ("Ádi Putra-W" -> "adi_putra_w"). Same rule as the database's
## public.username_base(), which makes the real usernames.
static func username_base(text: String) -> String:
	var out := ""
	for raw in text.to_lower():
		var ch: String = ACCENT_FOLD.get(raw, raw)
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif not out.is_empty() and not out.ends_with("_"):
			out += "_"
	return out.trim_suffix("_")


## A random funny nickname ("Bang Gorengan") no longer than
## [param max_length], never equal to [param avoid].
static func random_nickname(rng: RandomNumberGenerator, firsts: PackedStringArray,
		seconds: PackedStringArray, max_length: int, avoid: String = "") -> String:
	if firsts.is_empty() or seconds.is_empty():
		return ""
	var pick := ""
	for attempt in 12:
		var a := firsts[rng.randi_range(0, firsts.size() - 1)]
		var b := seconds[rng.randi_range(0, seconds.size() - 1)]
		pick = "%s %s" % [a, b]
		if pick.length() <= max_length and pick != avoid:
			return pick
	return pick.substr(0, max_length)
