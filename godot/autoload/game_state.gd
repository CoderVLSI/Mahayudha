extends Node
## Central autoload holding the Mahabharata character roster, Astra library,
## equipped loadout, match configuration, and resource path helpers.

signal character_selected(role: String, char_id: String)
signal astras_updated(astra_ids: Array)
signal match_state_changed(state_name: String)

const CHARACTER_ORDER: Array[String] = [
	"arjuna",
	"karna",
	"bhishmacharya",
	"dronacharya",
	"kripacharya",
	"ashwatthama",
]

## Mace duel heroes: a separate roster, so they never appear in the archery screens.
const MACE_ORDER: Array[String] = ["bhima", "duryodhana"]
const MACE_FIGHTERS: Dictionary = {
	"bhima": {
		"name": "Bhima", "title": "Son of the Wind", "faction": "Pandava",
		"lore": "The strongest of the Pandavas. Hits harder, takes more, and shakes the earth.",
		"max_hp": 1800.0, "power": 1.1, "tempo": 0.96, "move_speed": 5.6, "special": "quake", "special_name": "EARTHQUAKE",
		"color": Color(1.0, 0.62, 0.16),
	},
	"duryodhana": {
		"name": "Duryodhana", "title": "Prince of Hastinapura", "faction": "Kaurava",
		"lore": "Master of the mace. Faster and cleaner, with a body as hard as diamond, except for the thighs.",
		"max_hp": 1660.0, "power": 1.0, "tempo": 1.06, "move_speed": 6.0, "special": "vajra", "special_name": "DIAMOND BODY",
		"color": Color(0.72, 0.36, 1.0),
	},
}

const ASTRA_ORDER: Array[String] = [
	"agneyastra",
	"varunastra",
	"nagastra",
	"indrastra",
	"brahmastra",
	"pashupatastra",
	"narayanastra",
	"vajrastra",
	"vayavyastra",
	"garudastra",
	"suryastra",
	"parvatastra",
	"sammohanastra",
	"bhargavastra",
	"vasavishakti",
	"brahmashirsha",
]

const MAX_EQUIPPED_ASTRAS: int = 5
const DEFAULT_MATCH_DURATION: float = 300.0
const QUIVER_SIZE: int = 12

const CHARACTERS: Dictionary = {
	"arjuna": {
		"id": "arjuna",
		"name": "Arjuna",
		"title": "Pandava Prince",
		"faction": "Pandava",
		"bow_name": "Gandiva",
		"lore": "Unrivaled archer of dharma whose twin quivers never falter upon Kurukshetra.",
		"level": 5,
		"max_hp": 1600.0,
		"max_energy": 100.0,
		"energy_regen": 8.5,
		"move_speed": 8.4,
		"damage": 78.0,
		"draw_speed": 1.15,
		"crit_chance": 0.20,
		"crit_mult": 1.55,
		"defense": 0.12,
		"cooldown_mult": 0.96,
		"accuracy": 0.97,
		"stats": {
			"power": 82,
			"speed": 86,
			"defense": 74,
			"astra_mastery": 90,
		},
		"primary_color": Color(0.16, 0.36, 0.78),
		"accent_color": Color(0.92, 0.73, 0.24),
		"portrait_path": "res://assets/icons/portrait_arjuna.png",
		"model_path": "res://assets/models/arjuna.glb",
	},
	"karna": {
		"id": "karna",
		"name": "Karna",
		"title": "Anga King",
		"faction": "Kaurava",
		"bow_name": "Vijaya",
		"lore": "Sun-born sovereign clad in golden Kavach whose blazing shafts shatter all shields.",
		"level": 5,
		"max_hp": 1640.0,
		"max_energy": 100.0,
		"energy_regen": 8.0,
		"move_speed": 8.0,
		"damage": 90.0,
		"draw_speed": 1.05,
		"crit_chance": 0.22,
		"crit_mult": 1.60,
		"defense": 0.15,
		"cooldown_mult": 1.00,
		"accuracy": 0.93,
		"stats": {
			"power": 96,
			"speed": 78,
			"defense": 80,
			"astra_mastery": 88,
		},
		"primary_color": Color(0.74, 0.15, 0.15),
		"accent_color": Color(0.98, 0.76, 0.20),
		"portrait_path": "res://assets/icons/portrait_karna.png",
		"model_path": "res://assets/models/karna.glb",
	},
	"bhishmacharya": {
		"id": "bhishmacharya",
		"name": "Bhishmacharya",
		"title": "Grand Patriarch",
		"faction": "Kaurava",
		"bow_name": "Silver Greatbow",
		"lore": "Undefeated guardian of Hastinapura combining towering resilience with glacial precision.",
		"level": 5,
		"max_hp": 1860.0,
		"max_energy": 100.0,
		"energy_regen": 7.6,
		"move_speed": 7.3,
		"damage": 84.0,
		"draw_speed": 1.00,
		"crit_chance": 0.16,
		"crit_mult": 1.50,
		"defense": 0.24,
		"cooldown_mult": 1.02,
		"accuracy": 0.95,
		"stats": {
			"power": 86,
			"speed": 68,
			"defense": 96,
			"astra_mastery": 86,
		},
		"primary_color": Color(0.84, 0.86, 0.90),
		"accent_color": Color(0.58, 0.74, 0.92),
		"portrait_path": "res://assets/icons/portrait_bhishmacharya.png",
		"model_path": "res://assets/models/bhishmacharya.glb",
	},
	"dronacharya": {
		"id": "dronacharya",
		"name": "Dronacharya",
		"title": "Supreme Guru",
		"faction": "Kaurava",
		"bow_name": "Gilded Ashbow",
		"lore": "Master preceptor of every celestial weapon, cycling devastating Astras with unmatched speed.",
		"level": 5,
		"max_hp": 1540.0,
		"max_energy": 115.0,
		"energy_regen": 10.5,
		"move_speed": 8.1,
		"damage": 76.0,
		"draw_speed": 1.18,
		"crit_chance": 0.18,
		"crit_mult": 1.50,
		"defense": 0.14,
		"cooldown_mult": 0.78,
		"accuracy": 0.96,
		"stats": {
			"power": 79,
			"speed": 82,
			"defense": 72,
			"astra_mastery": 98,
		},
		"primary_color": Color(0.86, 0.44, 0.12),
		"accent_color": Color(0.95, 0.78, 0.30),
		"portrait_path": "res://assets/icons/portrait_dronacharya.png",
		"model_path": "res://assets/models/dronacharya.glb",
	},
	"kripacharya": {
		"id": "kripacharya",
		"name": "Kripacharya",
		"title": "Royal Preceptor",
		"faction": "Kaurava",
		"bow_name": "Emerald Ashbow",
		"lore": "Immortal sage-warrior prized for blinding footwork, rapid volleys, and lethal precision.",
		"level": 5,
		"max_hp": 1500.0,
		"max_energy": 100.0,
		"energy_regen": 9.2,
		"move_speed": 9.4,
		"damage": 74.0,
		"draw_speed": 1.32,
		"crit_chance": 0.28,
		"crit_mult": 1.65,
		"defense": 0.11,
		"cooldown_mult": 0.88,
		"accuracy": 0.98,
		"stats": {
			"power": 76,
			"speed": 96,
			"defense": 69,
			"astra_mastery": 84,
		},
		"primary_color": Color(0.14, 0.56, 0.36),
		"accent_color": Color(0.92, 0.76, 0.28),
		"portrait_path": "res://assets/icons/portrait_kripacharya.png",
		"model_path": "res://assets/models/kripacharya.glb",
	},
	"ashwatthama": {
		"id": "ashwatthama",
		"name": "Ashwatthama",
		"title": "Son of Drona",
		"faction": "Kaurava",
		"bow_name": "Rudra Warbow",
		"lore": "Drona's deathless son, born with a gem upon his brow and the wrath of Rudra in his arrows.",
		"level": 5,
		"max_hp": 1480.0,
		"max_energy": 110.0,
		"energy_regen": 9.4,
		"move_speed": 8.6,
		"damage": 84.0,
		"draw_speed": 1.20,
		"crit_chance": 0.25,
		"crit_mult": 1.70,
		"defense": 0.09,
		"cooldown_mult": 0.88,
		"accuracy": 0.94,
		"stats": {
			"power": 92,
			"speed": 87,
			"defense": 66,
			"astra_mastery": 94,
		},
		"primary_color": Color(0.42, 0.10, 0.07),
		"accent_color": Color(1.0, 0.38, 0.18),
		"portrait_path": "res://assets/icons/portrait_ashwatthama.png",
		"model_path": "res://assets/models/ashwatthama.glb",
	},
}

const ASTRAS: Dictionary = {
	"agneyastra": {
		"id": "agneyastra",
		"name": "Agneyastra",
		"element": "Fire",
		"short_effect": "Fire Pillar + Burn",
		"description": "Invokes Agni to erupt a blazing fire pillar that sears foes over time.",
		"damage": 145.0,
		"energy_cost": 28.0,
		"cooldown": 7.0,
		"speed": 36.0,
		"aoe_radius": 4.2,
		"is_ultimate": false,
		"color_primary": Color(1.0, 0.42, 0.08),
		"color_secondary": Color(1.0, 0.84, 0.22),
		"icon_path": "res://assets/icons/astra_agneyastra.png",
		"sfx_id": "astra_agneyastra",
		"burn_dps": 18.0,
		"burn_duration": 4.0,
		"slow_factor": 1.0,
		"slow_duration": 0.0,
		"knockback": 3.5,
		"homing": false,
		"poison_dps": 0.0,
		"poison_duration": 0.0,
		"stun_duration": 0.0,
		"armor_pierce": false,
		"volley_count": 1,
		"shield_break": false,
	},
	"varunastra": {
		"id": "varunastra",
		"name": "Varunastra",
		"element": "Water",
		"short_effect": "Tidal Slow + Knockback",
		"description": "Unleashes a surging crescent wave that hurls enemies back and slows their stride.",
		"damage": 120.0,
		"energy_cost": 24.0,
		"cooldown": 6.5,
		"speed": 34.0,
		"aoe_radius": 4.5,
		"is_ultimate": false,
		"color_primary": Color(0.16, 0.62, 1.0),
		"color_secondary": Color(0.72, 0.94, 1.0),
		"icon_path": "res://assets/icons/astra_varunastra.png",
		"sfx_id": "astra_varunastra",
		"burn_dps": 0.0,
		"burn_duration": 0.0,
		"slow_factor": 0.55,
		"slow_duration": 3.5,
		"knockback": 10.0,
		"homing": false,
		"poison_dps": 0.0,
		"poison_duration": 0.0,
		"stun_duration": 0.0,
		"armor_pierce": false,
		"volley_count": 1,
		"shield_break": false,
	},
	"nagastra": {
		"id": "nagastra",
		"name": "Nagastra",
		"element": "Serpent",
		"short_effect": "Homing + Poison DoT",
		"description": "Coils emerald serpent energy around the arrow to pursue its target and inflict venom.",
		"damage": 135.0,
		"energy_cost": 30.0,
		"cooldown": 8.0,
		"speed": 30.0,
		"aoe_radius": 2.4,
		"is_ultimate": false,
		"color_primary": Color(0.12, 0.92, 0.42),
		"color_secondary": Color(0.66, 1.0, 0.34),
		"icon_path": "res://assets/icons/astra_nagastra.png",
		"sfx_id": "astra_nagastra",
		"burn_dps": 0.0,
		"burn_duration": 0.0,
		"slow_factor": 0.85,
		"slow_duration": 2.0,
		"knockback": 2.0,
		"homing": true,
		"poison_dps": 22.0,
		"poison_duration": 4.5,
		"stun_duration": 0.0,
		"armor_pierce": false,
		"volley_count": 1,
		"shield_break": false,
	},
	"indrastra": {
		"id": "indrastra",
		"name": "Indrastra",
		"element": "Lightning",
		"short_effect": "Lightning Strike + Stun",
		"description": "Calls down Indra's storm lance at blazing speed, briefly stunning struck foes.",
		"damage": 160.0,
		"energy_cost": 34.0,
		"cooldown": 9.0,
		"speed": 58.0,
		"aoe_radius": 3.8,
		"is_ultimate": false,
		"color_primary": Color(0.56, 0.42, 1.0),
		"color_secondary": Color(0.88, 0.92, 1.0),
		"icon_path": "res://assets/icons/astra_indrastra.png",
		"sfx_id": "astra_indrastra",
		"burn_dps": 0.0,
		"burn_duration": 0.0,
		"slow_factor": 1.0,
		"slow_duration": 0.0,
		"knockback": 5.0,
		"homing": false,
		"poison_dps": 0.0,
		"poison_duration": 0.0,
		"stun_duration": 1.15,
		"armor_pierce": false,
		"volley_count": 1,
		"shield_break": false,
	},
	"brahmastra": {
		"id": "brahmastra",
		"name": "Brahmastra",
		"element": "Cosmic",
		"short_effect": "Sky Beam Massive AoE",
		"description": "The supreme celestial shaft that darkens the sky and erupts in a radiant cosmic pillar.",
		"damage": 290.0,
		"energy_cost": 60.0,
		"cooldown": 16.0,
		"speed": 42.0,
		"aoe_radius": 7.5,
		"is_ultimate": true,
		"color_primary": Color(1.0, 0.80, 0.24),
		"color_secondary": Color(1.0, 0.96, 0.72),
		"icon_path": "res://assets/icons/astra_brahmastra.png",
		"sfx_id": "astra_brahmastra",
		"burn_dps": 20.0,
		"burn_duration": 3.0,
		"slow_factor": 0.65,
		"slow_duration": 2.0,
		"knockback": 12.0,
		"homing": false,
		"poison_dps": 0.0,
		"poison_duration": 0.0,
		"stun_duration": 0.8,
		"armor_pierce": true,
		"volley_count": 1,
		"shield_break": true,
	},
	"pashupatastra": {
		"id": "pashupatastra",
		"name": "Pashupatastra",
		"element": "Divine",
		"short_effect": "Armor-Piercing Surge",
		"description": "Crimson-violet divine devastation that pierces all armor and ignores defense.",
		"damage": 225.0,
		"energy_cost": 48.0,
		"cooldown": 12.5,
		"speed": 46.0,
		"aoe_radius": 4.8,
		"is_ultimate": true,
		"color_primary": Color(0.86, 0.14, 0.56),
		"color_secondary": Color(0.56, 0.24, 1.0),
		"icon_path": "res://assets/icons/astra_pashupatastra.png",
		"sfx_id": "astra_pashupatastra",
		"burn_dps": 0.0,
		"burn_duration": 0.0,
		"slow_factor": 1.0,
		"slow_duration": 0.0,
		"knockback": 8.0,
		"homing": false,
		"poison_dps": 0.0,
		"poison_duration": 0.0,
		"stun_duration": 0.5,
		"armor_pierce": true,
		"volley_count": 1,
		"shield_break": false,
	},
	"narayanastra": {
		"id": "narayanastra",
		"name": "Narayanastra",
		"element": "Radiance",
		"short_effect": "Volley of 5 Radiant Arrows",
		"description": "Unleashes a fan of five radiant golden arrows that saturate the battlefield.",
		"damage": 68.0,
		"energy_cost": 36.0,
		"cooldown": 9.5,
		"speed": 44.0,
		"aoe_radius": 2.2,
		"is_ultimate": false,
		"color_primary": Color(1.0, 0.86, 0.34),
		"color_secondary": Color(1.0, 0.58, 0.18),
		"icon_path": "res://assets/icons/astra_narayanastra.png",
		"sfx_id": "astra_narayanastra",
		"burn_dps": 0.0,
		"burn_duration": 0.0,
		"slow_factor": 1.0,
		"slow_duration": 0.0,
		"knockback": 2.5,
		"homing": false,
		"poison_dps": 0.0,
		"poison_duration": 0.0,
		"stun_duration": 0.0,
		"armor_pierce": false,
		"volley_count": 5,
		"shield_break": false,
	},
	"vajrastra": {
		"id": "vajrastra",
		"name": "Vajrastra",
		"element": "Storm",
		"short_effect": "Thunderbolt Shield-Break",
		"description": "Hurls a cyan-gold thunderbolt that shatters armor and staggers the opponent.",
		"damage": 175.0,
		"energy_cost": 32.0,
		"cooldown": 8.5,
		"speed": 54.0,
		"aoe_radius": 3.5,
		"is_ultimate": false,
		"color_primary": Color(0.22, 0.88, 1.0),
		"color_secondary": Color(1.0, 0.90, 0.40),
		"icon_path": "res://assets/icons/astra_vajrastra.png",
		"sfx_id": "astra_vajrastra",
		"burn_dps": 0.0,
		"burn_duration": 0.0,
		"slow_factor": 0.78,
		"slow_duration": 1.5,
		"knockback": 9.0,
		"homing": false,
		"poison_dps": 0.0,
		"poison_duration": 0.0,
		"stun_duration": 0.75,
		"armor_pierce": true,
		"volley_count": 1,
		"shield_break": true,
	},
	"vayavyastra": {
		"id": "vayavyastra",
		"name": "Vayavyastra",
		"element": "Wind",
		"short_effect": "Gale Blast + Scatter Arrows",
		"description": "Vayu's gale hurls the foe across the field and scatters every enemy shot in the air.",
		"damage": 95.0,
		"energy_cost": 26.0,
		"cooldown": 8.0,
		"speed": 40.0,
		"aoe_radius": 5.0,
		"is_ultimate": false,
		"color_primary": Color(0.62, 0.9, 0.86),
		"color_secondary": Color(0.93, 1, 0.97),
		"icon_path": "res://assets/icons/astra_vayavyastra.png",
		"sfx_id": "astra_vayavyastra",
		"burn_dps": 0.0,
		"burn_duration": 0.0,
		"slow_factor": 0.8,
		"slow_duration": 1.5,
		"knockback": 22.0,
		"homing": false,
		"poison_dps": 0.0,
		"poison_duration": 0.0,
		"stun_duration": 0.0,
		"armor_pierce": false,
		"volley_count": 1,
		"shield_break": false,
		"clear_arrows": true,
	},
	"garudastra": {
		"id": "garudastra",
		"name": "Garudastra",
		"element": "Celestial Eagle",
		"short_effect": "3 Hunting Eagles + Cleanse",
		"description": "Garuda's golden eagles hunt the target and burn all venom, fire and slowness from the caster.",
		"damage": 62.0,
		"energy_cost": 32.0,
		"cooldown": 10.0,
		"speed": 34.0,
		"aoe_radius": 1.6,
		"is_ultimate": false,
		"color_primary": Color(1.0, 0.68, 0.16),
		"color_secondary": Color(1, 0.93, 0.62),
		"icon_path": "res://assets/icons/astra_garudastra.png",
		"sfx_id": "astra_garudastra",
		"burn_dps": 0.0,
		"burn_duration": 0.0,
		"slow_factor": 1.0,
		"slow_duration": 0.0,
		"knockback": 2.0,
		"homing": true,
		"poison_dps": 0.0,
		"poison_duration": 0.0,
		"stun_duration": 0.0,
		"armor_pierce": false,
		"volley_count": 3,
		"shield_break": false,
		"turn_rate": 2.4,
		"cleanse": true,
	},
	"suryastra": {
		"id": "suryastra",
		"name": "Suryastra",
		"element": "Sun",
		"short_effect": "Solar Burn + Energy Drain",
		"description": "A spear of noon sunlight that scorches the foe and dries up their divine energy.",
		"damage": 130.0,
		"energy_cost": 34.0,
		"cooldown": 9.5,
		"speed": 62.0,
		"aoe_radius": 3.2,
		"is_ultimate": false,
		"color_primary": Color(1.0, 0.6, 0.1),
		"color_secondary": Color(1, 0.95, 0.7),
		"icon_path": "res://assets/icons/astra_suryastra.png",
		"sfx_id": "astra_suryastra",
		"burn_dps": 24.0,
		"burn_duration": 4.0,
		"slow_factor": 1.0,
		"slow_duration": 0.0,
		"knockback": 3.0,
		"homing": false,
		"poison_dps": 0.0,
		"poison_duration": 0.0,
		"stun_duration": 0.0,
		"armor_pierce": false,
		"volley_count": 1,
		"shield_break": false,
		"energy_drain": 30.0,
	},
	"parvatastra": {
		"id": "parvatastra",
		"name": "Parvatastra",
		"element": "Mountain",
		"short_effect": "Falling Boulders",
		"description": "Tears mountain peaks from the earth and drops six boulders on the marked ground.",
		"damage": 92.0,
		"energy_cost": 38.0,
		"cooldown": 11.0,
		"speed": 38.0,
		"aoe_radius": 2.6,
		"is_ultimate": false,
		"color_primary": Color(0.72, 0.56, 0.38),
		"color_secondary": Color(0.95, 0.84, 0.62),
		"icon_path": "res://assets/icons/astra_parvatastra.png",
		"sfx_id": "astra_parvatastra",
		"burn_dps": 0.0,
		"burn_duration": 0.0,
		"slow_factor": 1.0,
		"slow_duration": 0.0,
		"knockback": 7.0,
		"homing": false,
		"poison_dps": 0.0,
		"poison_duration": 0.0,
		"stun_duration": 0.35,
		"armor_pierce": false,
		"volley_count": 1,
		"shield_break": false,
		"sky_count": 6,
		"sky_radius": 4.2,
		"sky_interval": 0.16,
		"sky_delay": 0.55,
		"visual": "boulder",
	},
	"sammohanastra": {
		"id": "sammohanastra",
		"name": "Sammohanastra",
		"element": "Illusion",
		"short_effect": "Long Stupor",
		"description": "The bewildering arrow that sank whole armies into sleep. Little harm, but a long stupor.",
		"damage": 45.0,
		"energy_cost": 36.0,
		"cooldown": 13.0,
		"speed": 40.0,
		"aoe_radius": 3.0,
		"is_ultimate": false,
		"color_primary": Color(0.92, 0.45, 0.86),
		"color_secondary": Color(1, 0.8, 0.96),
		"icon_path": "res://assets/icons/astra_sammohanastra.png",
		"sfx_id": "astra_sammohanastra",
		"burn_dps": 0.0,
		"burn_duration": 0.0,
		"slow_factor": 1.0,
		"slow_duration": 0.0,
		"knockback": 0.0,
		"homing": false,
		"poison_dps": 0.0,
		"poison_duration": 0.0,
		"stun_duration": 2.2,
		"armor_pierce": false,
		"volley_count": 1,
		"shield_break": false,
	},
	"bhargavastra": {
		"id": "bhargavastra",
		"name": "Bhargavastra",
		"element": "Parashurama",
		"short_effect": "Rain of 14 Arrows",
		"description": "Parashurama's gift to Karna: the sky opens and arrows pour over the enemy.",
		"damage": 42.0,
		"energy_cost": 42.0,
		"cooldown": 12.0,
		"speed": 52.0,
		"aoe_radius": 1.5,
		"is_ultimate": false,
		"color_primary": Color(0.95, 0.3, 0.14),
		"color_secondary": Color(1, 0.74, 0.42),
		"icon_path": "res://assets/icons/astra_bhargavastra.png",
		"sfx_id": "astra_bhargavastra",
		"burn_dps": 0.0,
		"burn_duration": 0.0,
		"slow_factor": 1.0,
		"slow_duration": 0.0,
		"knockback": 1.0,
		"homing": false,
		"poison_dps": 0.0,
		"poison_duration": 0.0,
		"stun_duration": 0.0,
		"armor_pierce": false,
		"volley_count": 1,
		"shield_break": false,
		"sky_count": 14,
		"sky_radius": 5.0,
		"sky_interval": 0.07,
		"sky_delay": 0.45,
	},
	"vasavishakti": {
		"id": "vasavishakti",
		"name": "Vasavi Shakti",
		"element": "Indra's Dart",
		"short_effect": "One Use: Pierces Everything",
		"description": "Indra's own dart, granted to Karna. It may be thrown only once in a battle.",
		"damage": 420.0,
		"energy_cost": 55.0,
		"cooldown": 20.0,
		"speed": 72.0,
		"aoe_radius": 2.4,
		"is_ultimate": true,
		"color_primary": Color(0.6, 0.8, 1.0),
		"color_secondary": Color(1, 1, 0.92),
		"icon_path": "res://assets/icons/astra_vasavishakti.png",
		"sfx_id": "astra_vasavishakti",
		"burn_dps": 0.0,
		"burn_duration": 0.0,
		"slow_factor": 1.0,
		"slow_duration": 0.0,
		"knockback": 14.0,
		"homing": false,
		"poison_dps": 0.0,
		"poison_duration": 0.0,
		"stun_duration": 0.6,
		"armor_pierce": true,
		"volley_count": 1,
		"shield_break": true,
		"max_uses": 1,
	},
	"brahmashirsha": {
		"id": "brahmashirsha",
		"name": "Brahmashirsha",
		"element": "Annihilation",
		"short_effect": "Four-Headed Cataclysm",
		"description": "The forbidden weapon Ashwatthama loosed in wrath: four blazing heads that scorch the land.",
		"damage": 105.0,
		"energy_cost": 70.0,
		"cooldown": 19.0,
		"speed": 34.0,
		"aoe_radius": 4.0,
		"is_ultimate": true,
		"color_primary": Color(1.0, 0.2, 0.08),
		"color_secondary": Color(1, 0.7, 0.34),
		"icon_path": "res://assets/icons/astra_brahmashirsha.png",
		"sfx_id": "astra_brahmashirsha",
		"burn_dps": 22.0,
		"burn_duration": 4.0,
		"slow_factor": 1.0,
		"slow_duration": 0.0,
		"knockback": 6.0,
		"homing": false,
		"poison_dps": 0.0,
		"poison_duration": 0.0,
		"stun_duration": 0.0,
		"armor_pierce": true,
		"volley_count": 1,
		"shield_break": false,
		"sky_count": 4,
		"sky_radius": 3.4,
		"sky_interval": 0.22,
		"sky_delay": 0.75,
	},
}

# Match & selection state
var selected_player_char: String = "arjuna"
var selected_opponent_char: String = "bhishmacharya"
## Signature weapons each hero wields when controlled by the AI.
const HERO_ASTRAS: Dictionary = {
	"arjuna": ["pashupatastra", "agneyastra", "vayavyastra", "indrastra", "sammohanastra"],
	"karna": ["vasavishakti", "bhargavastra", "suryastra", "nagastra", "vajrastra"],
	"bhishmacharya": ["varunastra", "agneyastra", "parvatastra", "indrastra", "brahmastra"],
	"dronacharya": ["brahmastra", "narayanastra", "vayavyastra", "agneyastra", "vajrastra"],
	"kripacharya": ["varunastra", "garudastra", "parvatastra", "indrastra", "sammohanastra"],
	"ashwatthama": ["brahmashirsha", "narayanastra", "agneyastra", "nagastra", "bhargavastra"],
}

var selected_astras: Array[String] = [
	"agneyastra",
	"varunastra",
	"nagastra",
	"indrastra",
	"brahmastra",
]
var game_mode: String = "solo_ai"  # "solo_ai" | "multiplayer"
var mace_hero: String = "bhima"
var difficulty: int = 1  # 0 easy, 1 normal, 2 hard
var match_duration: float = DEFAULT_MATCH_DURATION
var winner_id: String = ""  # "player", "opponent", "draw", or ""
var player_name: String = "Arjuna"
var opponent_name: String = "Bhishmacharya"
var is_multiplayer_host: bool = true
var current_room_code: String = ""
var match_stats: Dictionary = {}


const CONTROLS_PATH := "user://controls.cfg"
var aim_speed: float = 1.0  # 0.4 slow to 2.0 fast
var vibration: bool = true
var full_screen: bool = true  # on a computer; F11 changes it


func save_controls() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "aim_speed", aim_speed)
	cfg.set_value("controls", "vibration", vibration)
	cfg.set_value("controls", "full_screen", full_screen)
	cfg.save(CONTROLS_PATH)


func _load_controls() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONTROLS_PATH) == OK:
		aim_speed = clampf(float(cfg.get_value("controls", "aim_speed", 1.0)), 0.4, 2.0)
		vibration = bool(cfg.get_value("controls", "vibration", true))
		full_screen = bool(cfg.get_value("controls", "full_screen", true))


## A computer, and not the editor or a test.
func is_desktop_game() -> bool:
	return OS.has_feature("pc") and OS.has_feature("template")


func set_full_screen(on: bool) -> void:
	full_screen = on
	get_window().mode = Window.MODE_FULLSCREEN if on else Window.MODE_MAXIMIZED
	save_controls()


func _on_window_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		set_full_screen(not full_screen)


func _ready() -> void:
	_load_controls()
	if is_desktop_game():
		get_window().window_input.connect(_on_window_input)  # works while the game is paused, too
		if full_screen:
			get_window().mode = Window.MODE_FULLSCREEN
	_ensure_valid_selections()


func _ensure_valid_selections() -> void:
	if not CHARACTERS.has(selected_player_char):
		selected_player_char = CHARACTER_ORDER[0]
	if not CHARACTERS.has(selected_opponent_char):
		selected_opponent_char = CHARACTER_ORDER[2]
	if selected_astras.size() != MAX_EQUIPPED_ASTRAS:
		selected_astras = [
			"agneyastra",
			"varunastra",
			"nagastra",
			"indrastra",
			"brahmastra",
		]


func get_character(char_id: String) -> Dictionary:
	char_id = HeroRig.LENDS.get(char_id, char_id)  # who fights with another's bow fights as they do
	if CHARACTERS.has(char_id):
		return CHARACTERS[char_id]
	return CHARACTERS[CHARACTER_ORDER[0]]


func get_astra(astra_id: String) -> Dictionary:
	if ASTRAS.has(astra_id):
		return ASTRAS[astra_id]
	return ASTRAS[ASTRA_ORDER[0]]


func get_all_characters() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for id in CHARACTER_ORDER:
		list.append(CHARACTERS[id])
	return list


func get_all_astras() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for id in ASTRA_ORDER:
		list.append(ASTRAS[id])
	return list


func get_equipped_astras() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for id in selected_astras:
		if ASTRAS.has(id):
			list.append(ASTRAS[id])
	return list


func set_player_character(char_id: String) -> void:
	if CHARACTERS.has(char_id):
		selected_player_char = char_id
		if game_mode == "solo_ai":
			player_name = CHARACTERS[char_id]["name"]
		character_selected.emit("player", char_id)


func set_opponent_character(char_id: String) -> void:
	if CHARACTERS.has(char_id):
		selected_opponent_char = char_id
		if game_mode == "solo_ai":
			opponent_name = CHARACTERS[char_id]["name"]
		character_selected.emit("opponent", char_id)


func set_equipped_astra(slot_index: int, astra_id: String) -> void:
	if slot_index < 0 or slot_index >= MAX_EQUIPPED_ASTRAS:
		return
	if not ASTRAS.has(astra_id):
		return
	var existing_index: int = selected_astras.find(astra_id)
	if existing_index != -1 and existing_index != slot_index:
		var temp: String = selected_astras[slot_index]
		selected_astras[slot_index] = astra_id
		selected_astras[existing_index] = temp
	else:
		selected_astras[slot_index] = astra_id
	astras_updated.emit(selected_astras.duplicate())


func set_equipped_astras(astra_ids: Array) -> void:
	var cleaned: Array[String] = []
	for raw_id in astra_ids:
		var id: String = str(raw_id)
		if ASTRAS.has(id) and not cleaned.has(id):
			cleaned.append(id)
		if cleaned.size() >= MAX_EQUIPPED_ASTRAS:
			break
	for fallback_id in ASTRA_ORDER:
		if cleaned.size() >= MAX_EQUIPPED_ASTRAS:
			break
		if not cleaned.has(fallback_id):
			cleaned.append(fallback_id)
	selected_astras = cleaned
	astras_updated.emit(selected_astras.duplicate())


func get_character_portrait_path(char_id: String) -> String:
	return "res://assets/icons/portrait_%s.png" % char_id


func get_character_model_path(char_id: String) -> String:
	return "res://assets/models/%s.glb" % char_id


func get_astra_icon_path(astra_id: String) -> String:
	return "res://assets/icons/astra_%s.png" % astra_id


func get_logo_path() -> String:
	return "res://assets/icons/mahayudha_logo.png"


func get_quiver_icon_path() -> String:
	return "res://assets/icons/icon_quiver.png"


func reset_match_state() -> void:
	winner_id = ""
	match_duration = DEFAULT_MATCH_DURATION
	match_stats = {
		"arrows_fired": 0,
		"arrows_hit": 0,
		"astras_cast": 0,
		"damage_dealt": 0.0,
		"time_elapsed": 0.0,
	}
	match_state_changed.emit("reset")
