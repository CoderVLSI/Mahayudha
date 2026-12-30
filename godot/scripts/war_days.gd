class_name WarDays
extends RefCounted
## The eighteen days of Kurukshetra and what came after, following the Mahabharata's war books.
##
## A day: `before` and `after` are story lines [speaker, words, direction]; a line ["@", "2.47"] shows
## that verse of the Gita. Directions are explained in cutscene.gd. `verse` is the day's own verse, from the chapter with the day's number. `gift` is the
## astra won. `battles` are fought in order:
##   hero, foe      who fights (the mace duel when the hero is Bhima)
##   goal           told to the player
##   rule           "" win the duel, "hold" stay alive until the clock runs out, "sunset" win before it does
##   falls          the foe really falls here; otherwise they withdraw alive, as the epic tells it
##   skill, hp      how well the foe fights on Normal (0..1), and their health against the usual
##   light          morning, noon, dusk, storm, night or eclipse
##   (in a line: ride:arjuna:krishna shot:ride   he stands on his chariot, Krishna drives it past the armies)
##   war            what the armies do when a part begins (see cutscene.gd); otherwise they fight by day and rest at night
##   peace          the war is over: the fallen lie round this battle, and nobody fights beside it
##   on_foot        who has lost his chariot, or left it; drivers: who holds whose reins
##   cues           [foe's health left, words, what happens]: "slow", or an astra the foe calls at once
##   lead           story lines told before a second or third battle

const READY := 19  # days that can be played

const FIRST_ASTRAS := ["agneyastra", "varunastra", "indrastra", "vayavyastra", "parvatastra"]

const NAMES := {
	"sanjaya": "Sanjaya", "krishna": "Krishna", "yudhishthira": "Yudhishthira", "abhimanyu": "Abhimanyu", "vyasa": "Vyasa",
	"arjuna": "Arjuna", "karna": "Karna", "bhishmacharya": "Bhishma", "dronacharya": "Drona", "kripacharya": "Kripa",
	"ashwatthama": "Ashwatthama", "bhima": "Bhima", "duryodhana": "Duryodhana", "nakula": "Nakula", "sahadeva": "Sahadeva",
	"dhritarashtra": "Dhritarashtra", "draupadi": "Draupadi", "kunti": "Kunti", "gandhari": "Gandhari",
	"iravan": "Iravan", "uttara": "Uttara", "yuyutsu": "Yuyutsu", "chekitana": "Chekitana",
	"dhrishtadyumna": "Dhrishtadyumna", "dushasana": "Dushasana", "jayadratha": "Jayadratha", "shalya": "Shalya", "ghatotkacha": "Ghatotkacha", "satyaki": "Satyaki",
	"shikhandi": "Shikhandi", "shakuni": "Shakuni", "vikarna": "Vikarna", "bhagadatta": "Bhagadatta", "drupada": "Drupada", "virata": "Virata", "kritavarma": "Kritavarma",
	"bhurishravas": "Bhurishravas", "bahlika": "Bahlika", "susharma": "Susharma", "alambusha": "Alambusha", "prativindhya": "Prativindhya", "sutasoma": "Sutasoma",
	"shrutakarma": "Shrutakarma", "shatanika": "Shatanika", "shrutasena": "Shrutasena",
}

## They step into a scene for the lines that name them, and are gone again after.
const PASSING := ["iravan", "uttara", "yuyutsu", "chekitana", "dhrishtadyumna", "dushasana", "jayadratha", "shalya", "ghatotkacha", "satyaki", "shikhandi", "shakuni", "vikarna",
	"bhagadatta", "drupada", "virata", "kritavarma", "bhurishravas", "bahlika", "susharma", "alambusha", "prativindhya", "sutasoma", "shrutakarma", "shatanika", "shrutasena"]

## Those who are not of a common man's size.
const SIZES := {"ghatotkacha": 1.18, "alambusha": 1.14, "duryodhana": 1.05, "bhima": 1.06, "bhagadatta": 1.04, "dushasana": 1.03, "bahlika": 0.96, "shatanika": 0.96, "shrutasena": 0.95}

## They are in the palace, far from the war: on the field Sanjaya is only a voice.
const PALACE := ["sanjaya", "dhritarashtra"]

## The names by which Krishna is called in the scenes, and what tradition takes them to mean.
const EPITHETS := {
	"Achyuta": "he who never falls", "Govinda": "the herdsman, protector of the cows", "Madhusudana": "slayer of the demon Madhu",
	"Janardana": "he to whom people turn for help", "Keshava": "he of the beautiful hair", "Purushottama": "the highest of persons",
	"Vishveshvara": "lord of the universe", "Yadava": "son of the house of Yadu", "Hrishikesha": "lord of the senses",
	"Varshneya": "son of the Vrishni clan", "Madhava": "lord of Lakshmi, born in the line of Madhu", "Vasudeva": "son of Vasudeva, and he who dwells in all",
	"Yogeshvara": "lord of yoga", "Keshinishudana": "slayer of the horse demon Keshi", "Jagannatha": "lord of the world",
}

## Verses as they are spoken in the scenes, where the reader's plain English only reports them.
const SPOKEN := {
	"1.1": "On the field of dharma, on the field of the Kurus, they gathered, eager for battle. My sons, and the sons of Pandu: what did they do, Sanjaya?",
	"2.3": "Do not give way to weakness, Partha. It does not suit you. Shake off this faint heart, and stand up, scorcher of foes!",
	"2.20": "The Self is never born, and it never dies. Unborn, eternal, ancient, it is not killed when the body is killed.",
	"4.7": "Whenever dharma fades, Bharata, and adharma rises, I bring myself forth into the world.",
	"4.8": "To protect the good, to destroy those who do evil, and to set dharma firm again, I am born in age after age.",
	"2.38": "Hold pleasure and pain, gain and loss, victory and defeat as equal, and make ready for battle. So you will do no wrong.",
	"2.22": "As a man puts off worn-out clothes and takes new ones, so the Self puts off worn-out bodies and enters others that are new.",
	"2.23": "Weapons do not cut it. Fire does not burn it. Water does not wet it, and the wind does not dry it.",
	"2.27": "For all who are born, death is certain, and for all who die, birth is certain. Do not grieve for what no one can change.",
	"4.42": "With the sword of knowledge, cut through this doubt in your heart, born of not knowing. Take your stand in yoga. Rise, Bharata!",
	"7.7": "There is nothing higher than me, Arjuna. All this world is strung on me, like pearls on a thread.",
	"8.7": "So remember me at all times, and fight. With your mind and your understanding given to me, you will come to me, without doubt.",
	"9.31": "Soon he becomes righteous, and finds lasting peace. Know it for certain, son of Kunti: no one devoted to me is ever lost.",
	"10.34": "I am death, who carries off everything, and the source of all that is yet to be. I am fame, grace, speech, memory, wisdom, steadiness and patience.",
	"16.21": "Threefold is the gate of this hell, which destroys the self: desire, anger and greed. So give up these three.",
	"17.20": "A gift given because it is right to give, to one who can do nothing in return, at the right place and time, to one who deserves it: that gift is pure.",
	"1.32": "I do not want victory, Krishna, nor a kingdom, nor its joys. What use is a kingdom to us, Govinda? What use are pleasures, or life itself?",
	"2.4": "How can I shoot at Bhishma and at Drona, Madhusudana? They deserve my reverence, destroyer of foes, not my arrows.",
	"2.7": "My mind no longer knows what is right. Tell me clearly what is better. I am your student. I have come to you. Teach me.",
	"3.1": "If you hold understanding higher than action, Janardana, why do you drive me to this terrible deed, Keshava?",
	"11.3": "You are all that you say you are, supreme Lord. And yet, Purushottama, I long to see it: your form as Lord of all.",
	"11.8": "You cannot see me with these eyes of yours. I give you a divine eye. Now look upon my power.",
	"11.16": "I see you everywhere, endless in form: so many arms, so many mouths and eyes! I find no end to you, no middle, no beginning, Vishveshvara, whose body is the universe.",
	"11.19": "Without beginning, without end, your arms past counting, the sun and the moon your eyes, your mouth a blazing fire. You scorch the whole universe with your light.",
	"11.24": "You touch the sky, blazing in every colour, your mouths wide open, your great eyes burning! My heart shakes within me, Vishnu. I can find no courage, and no peace.",
	"11.25": "Your mouths, terrible with tusks, like the fire at the end of time! I no longer know which way is which. Where can I hide? Have mercy, Lord of gods, home of the world!",
	"11.26": "All the sons of Dhritarashtra, and the crowds of kings! Bhishma, and Drona, and Karna! And our own greatest warriors with them...",
	"11.27": "They are rushing into your mouths, your terrible mouths! I see some caught between the teeth, their heads crushed to dust!",
	"11.29": "As moths fly into a blazing fire, faster and faster, to their death, so all these people rush into your mouths, to be destroyed.",
	"11.30": "You lick up all the worlds, and swallow them on every side with your mouths of flame. Your terrible light fills the universe, Vishnu, and burns it!",
	"11.35": "Hearing this, Arjuna, who wears the crown, trembled. He joined his hands, and bowed, and bowed again, and spoke to Krishna, stammering, in terror.",
	"11.45": "I have seen what no one ever saw before, and I am glad. But my mind shakes with fear. Show me the other form, O God. Have mercy.",
	"11.28": "As the many currents of rivers rush to the ocean, so these heroes of the world of men are rushing into your burning mouths.",
	"11.31": "Tell me who you are, in this terrible form. I bow to you, best of gods. Have mercy! I want to know you, who were there at the beginning.",
	"11.41": "I took you for my friend. I called out: Hey Krishna! Hey Yadava! Hey, my friend! I did not know your greatness. I spoke in carelessness, or in love.",
	"11.42": "If I made fun of you, Achyuta, when we played, or rested, or sat at our meals, alone or before others, forgive me. You are beyond all measure.",
	"11.46": "Let me see you as you were: with the crown, the mace, and the discus in your hand. You of a thousand arms, be again the one I know.",
	"11.51": "I see your gentle human face, Janardana. Now my mind is my own again.",
	"18.73": "My confusion is gone, Achyuta. By your grace I remember who I am. I stand firm, my doubts are gone. I will do as you say.",
}

const DAYS: Array[Dictionary] = [
	{
		"title": "The Song of the Lord", "war": {"before": "stand"}, "book": "Bhishma Parva", "verse": "1.47", "gift": "suryastra",
		"about": "Two armies wait on the field of Kurukshetra. Between them, Arjuna sees who he must fight, and lays down his bow.",
		"before": [
			["dhritarashtra", "How quiet the palace is. Have they all gone to the field, Sanjaya?", "place:palace shot:hall"],
			["sanjaya", "All of them, O King. Your sons, and your brother's sons.", "shot:close@sanjaya"],
			["dhritarashtra", "Vyasa offered my blind eyes sight for this war. I refused. I will not watch my family die. He gave it to you. See for me.", "shot:throne@dhritarashtra"],
			["@", "1.1", "shot:close@dhritarashtra"],
			["sanjaya", "I see it as if I stood there, O King. Eleven armies for your sons. Seven for the sons of Pandu.", "shot:sight@sanjaya"],
			["sanjaya", "Each waits for the other to begin.", "place:field shot:field cheer"],
			["sanjaya", "Before the first arrow, Yudhishthira put down his weapons and walked alone into our ranks. He touched the feet of Bhishma, of Drona and of Kripa, and asked their leave to fight them. They blessed him.", "shot:two@yudhishthira to:bhishmacharya go:yudhishthira:4.4 fold:yudhishthira light:morning"],
			["yudhishthira", "Whoever will stand with us, let him come over now. I will take him as my own.", "shot:low@yudhishthira to:yuyutsu raise:yudhishthira"],
			["yuyutsu", "I am Dhritarashtra's son. But my brothers are wrong, and I will fight for what is right.", "shot:close@yuyutsu go:yuyutsu:3.0 cheer"],
			["arjuna", "Achyuta, drive my chariot between the two armies. Let me see who has come to die here.", "shot:ride@arjuna ride:arjuna:krishna leave:yudhishthira"],
			["sanjaya", "He looked, and saw grandfathers, teachers, uncles, brothers, sons and friends, on both sides.", "shot:red"],
			["arjuna", "My limbs fail. My mouth is dry. Gandiva slips from my hand.", "shot:close@arjuna to:krishna kneel:arjuna"],
			["@", "1.32", "shot:low@arjuna to:krishna"],
			["@", "1.47", "shot:sun@arjuna"],
			["@", "2.3", "shot:close@krishna to:arjuna"], ["@", "2.4", "shot:close@arjuna to:krishna"], ["@", "2.7", "shot:over@arjuna to:krishna fold:arjuna"],
			["sanjaya", "Then, between the two armies, Krishna spoke to him.", "shot:two@krishna to:arjuna fold:arjuna"],
			["@", "2.20", "shot:medium@krishna to:arjuna fold:arjuna"], ["@", "2.47", "shot:close@krishna to:arjuna fold:arjuna"],
			["@", "3.1", "shot:close@arjuna to:krishna"],
			["@", "4.7", "shot:low@krishna to:arjuna bless:krishna"], ["@", "4.8", "shot:close@krishna to:arjuna bless:krishna"],
			["@", "11.3", "shot:over@arjuna to:krishna fold:arjuna"],
			["@", "11.8", "shot:face@krishna to:arjuna bless:krishna"],
			["@", "11.12", "place:cosmos shot:form_back@arjuna light:morning rise:arjuna"],
			["@", "11.16", "shot:form_rise@arjuna"],
			["@", "11.19", "shot:form_face@arjuna kneel:arjuna"],
			["@", "11.24", "shot:form_wrath@arjuna wrath roar rise:arjuna bless:arjuna go:arjuna:-1.3 tremble:arjuna:0.7 heart"],
			["@", "11.25", "shot:form_fear@arjuna bless:arjuna tremble:arjuna:1.0"],
			["@", "11.26", "shot:form_heroes@arjuna devour heroes"],
			["@", "11.27", "shot:form_jaws@arjuna quake"],
			["@", "11.28", "shot:form_river@arjuna"],
			["@", "11.29", "shot:form_throat@arjuna"],
			["@", "11.30", "shot:form_time@arjuna roar"],
			["@", "11.31", "shot:form_arjuna@arjuna kneel:arjuna fold:arjuna tremble:arjuna:1.2"],
			["@", "11.32", "shot:form_wrath@arjuna fold:arjuna thunder quake"],
			["@", "11.33", "shot:form_jaws@arjuna fold:arjuna"],
			["@", "11.35", "shot:form_side@arjuna fold:arjuna"],
			["@", "11.41", "shot:form_fear@arjuna fold:arjuna"],
			["@", "11.42", "shot:form_arjuna@arjuna fold:arjuna"],
			["@", "11.45", "shot:form_time@arjuna fold:arjuna"],
			["@", "11.46", "shot:form_fear@arjuna fold:arjuna tremble:arjuna:0.8"],
			["@", "11.51", "place:field shot:over@arjuna to:krishna fold:arjuna"],
			["@", "18.66", "shot:close@krishna to:arjuna bless:krishna"],
			["@", "18.73", "shot:close@arjuna to:krishna rise:arjuna"],
			["sanjaya", "Arjuna took up his bow. The conches sounded, and the sky shook.", "shot:ride@arjuna ride:arjuna:krishna light:morning conch conch:krishna war:charge draw:arjuna"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "bhishmacharya", "goal": "Hold your own against Bhishma until he turns away", "rule": "", "skill": 0.06, "hp": 0.62, "light": "morning",
			"cues": [[0.5, "BHISHMA SMILES: \"WELL SHOT, CHILD\"", ""]],
		}],
		"after": [
			["bhishmacharya", "Child, I taught you to walk. It is good to see how well you stand.", "shot:close@bhishmacharya rise:bhishmacharya"],
			["sanjaya", "But the first day was Bhishma's. Young Uttara, prince of Virata, rode an elephant at King Shalya, and Shalya's spear went through his armour.", "shot:facing@uttara to:shalya mount:uttara light:dusk thunder raise:uttara"],
			["sanjaya", "His brother Shveta fell to Bhishma. The Pandavas went to their tents in grief.", "shot:field"],
		],
	},
	{
		"title": "The Heron and the Patriarch", "book": "Bhishma Parva", "verse": "2.38", "gift": "nagastra",
		"about": "The Pandavas draw up in the shape of a great heron. Arjuna sets out to stop Bhishma, and the two are so evenly matched that both armies stand and watch.",
		"before": [
			["yudhishthira", "Yesterday he burned through us like fire through dry grass. If no one stops the grandfather, there will be no army left to lead.", "shot:medium@yudhishthira to:arjuna"],
			["arjuna", "Take me to him, Krishna.", "shot:close@arjuna to:krishna"],
			["krishna", "Then look well, Arjuna. That is the chariot with the palm-tree banner. No one has ever beaten the man who stands in it.", "shot:chariot@bhishmacharya"],
			["@", "2.38", "shot:medium@krishna to:arjuna"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "bhishmacharya", "goal": "Drive Bhishma back", "rule": "", "skill": 0.11, "hp": 0.70, "light": "noon",
			"cues": [[0.6, "THE ARMIES CLASH ROUND YOUR WHEELS", ""], [0.3, "BHISHMA CALLS THE WATERS", "varunastra"]],
		}],
		"after": [
			["sanjaya", "The gods themselves could not tell them apart, except by their banners. Neither could overcome the other.", "shot:two@arjuna rise:bhishmacharya"],
			["sanjaya", "Elsewhere Bhima broke the army of the Kalingas, and killed their king. The second day belonged to the Pandavas.", "shot:field light:dusk cheer"],
		],
	},
	{
		"title": "The Vow and the Discus", "book": "Bhishma Parva", "verse": "3.22", "gift": "sammohanastra",
		"about": "Stung by Duryodhana's words, Bhishma fights as he never has. Arjuna still holds back, and Krishna, who swore not to fight, loses patience.",
		"before": [
			["duryodhana", "Grandfather, you love the Pandavas. If you will not fight them, tell me, and I will send for Karna.", "place:tent shot:medium@duryodhana to:bhishmacharya"],
			["bhishmacharya", "I have told you many times that they cannot be beaten. But today I will do what an old man can. Watch.", "shot:close@bhishmacharya to:duryodhana"],
			["sanjaya", "He was everywhere at once, O King. Wherever they looked, they saw Bhishma. And Arjuna's arrows were gentle, for he could not forget whose lap he had sat in.", "place:field shot:sky volley_red cast:bhishmacharya:agneyastra"],
			["sanjaya", "Then Krishna leapt down from the chariot, the discus burning in his hand, and ran at Bhishma.", "shot:walk@krishna to:bhishmacharya discus:krishna raise:krishna go:krishna:4.6 thunder"],
			["bhishmacharya", "Come, Lord of the world! To die by your hand would be an honour in all three worlds.", "shot:over@bhishmacharya to:krishna raise:krishna"],
			["arjuna", "Krishna, stop! You swore you would not fight. Keep your word, and I will keep mine. I will hold nothing back.", "shot:close@arjuna to:krishna raise:krishna go:arjuna:1.6"],
			["@", "3.22", "shot:medium@krishna to:arjuna discus_end:krishna"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "bhishmacharya", "goal": "Hold nothing back: drive Bhishma from the field", "rule": "", "skill": 0.16, "hp": 0.72, "light": "storm",
			"cues": [[0.7, "BHISHMA IS EVERYWHERE AT ONCE", "agneyastra"], [0.35, "KRISHNA: \"NOW, ARJUNA!\"", ""]],
		}],
		"after": [
			["sanjaya", "Arjuna drew Gandiva to his ear and loosed the weapon of Indra, and a rain of fire-bright arrows fell on our army until the sun went down.", "shot:sky volley fire_red cast:arjuna:indrastra"],
			["krishna", "Now you are fighting.", "shot:medium@krishna to:arjuna light:dusk win:arjuna"],
		],
	},
	{
		"title": "The Son of the Wind", "book": "Bhishma Parva", "verse": "4.42", "gift": "",
		"about": "Bhima goes into battle with his mace. Duryodhana sends a whole division of elephants against him, and then comes himself.",
		"before": [
			["duryodhana", "All the elephants, against one man. Go!", "shot:low@duryodhana tusks"],
			["sanjaya", "Bhima jumped down from his chariot with his mace, O King, and walked among the elephants like Indra among the mountains. They fell, and those that did not fall ran, and trampled our own men.", "shot:back@bhima tusks_go go:bhima:1.4 quake strike:bhima:quake"],
			["bhima", "Duryodhana! I have carried thirteen years of anger to this field. Come and take your share of it.", "shot:close@bhima"],
			["@", "4.42", "shot:low@krishna to:bhima"],
		],
		"battles": [{
			"hero": "bhima", "foe": "duryodhana", "goal": "Beat Duryodhana back with the mace", "rule": "", "skill": 0.16, "hp": 0.8, "light": "noon",
			"cues": [[0.5, "\"I LEARNED THE MACE FROM BALARAMA HIMSELF!\"", ""]],
		}],
		"after": [
			["sanjaya", "Eight of your sons died by Bhima's hand that day, O King.", "shot:back@bhima"],
			["yudhishthira", "Come here, brother. Tonight the whole camp is saying your name.", "shot:medium@yudhishthira to:bhima"],
			["nakula", "Eight in one day! Leave some of the war for us.", "shot:close@nakula to:bhima"],
			["sanjaya", "At dusk Ghatotkacha, Bhima's giant son, filled the field with illusions, and Bhishma called our army back to camp.", "shot:low@ghatotkacha light:night war:fight raise:ghatotkacha thunder"],
		],
	},
	{
		"title": "The Teacher's Son", "book": "Bhishma Parva", "verse": "5.18", "gift": "garudastra",
		"about": "Ashwatthama, only son of Drona, comes against Arjuna. They grew up under the same teacher.",
		"before": [
			["ashwatthama", "Arjuna! My father always said that you were his best pupil. Let us find out whether he was right.", "shot:low@ashwatthama"],
			["arjuna", "You are my teacher's son, and dear to him. I would rather not hurt you.", "shot:close@arjuna"],
			["ashwatthama", "Then you will lose.", "shot:face@ashwatthama draw:ashwatthama"],
			["@", "5.18", "shot:close@krishna to:arjuna"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "ashwatthama", "goal": "Defeat Ashwatthama, but spare him", "rule": "", "skill": 0.13, "hp": 0.74, "light": "noon",
			"foe_astras": ["agneyastra", "nagastra", "vayavyastra", "indrastra", "suryastra"],
			"cues": [[0.5, "\"IS THAT ALL MY FATHER TAUGHT YOU?\"", "nagastra"]],
		}],
		"after": [
			["sanjaya", "Arjuna pierced his armour. Ashwatthama did not flinch, and did not leave the field. Then Arjuna remembered whose son this was, and turned his chariot away.", "shot:two@ashwatthama draw:arjuna"],
			["arjuna", "He is my teacher's only child. Let him live.", "shot:close@arjuna"],
		],
	},
	{
		"title": "Alone into the Host", "book": "Bhishma Parva", "verse": "6.5", "gift": "",
		"about": "Bhima leaves his chariot and walks into the enemy army on foot, looking for the sons of Dhritarashtra.",
		"before": [
			["bhima", "Hold the horses here, charioteer. I will be back when I have finished.", "shot:medium@bhima"],
			["sanjaya", "He went in on foot with his mace, and our army closed behind him. Dhrishtadyumna found his chariot empty, and wept, and followed the path of broken elephants to find him.", "shot:walk@dhrishtadyumna go:dhrishtadyumna:3.2 go:bhima:3.2 cheer"],
			["duryodhana", "He is one man, on foot! Must I do everything myself?", "shot:low@duryodhana to:bhima"],
			["@", "6.5", "shot:medium@krishna to:bhima bless:krishna"],
		],
		"battles": [{
			"hero": "bhima", "foe": "duryodhana", "goal": "Defeat Duryodhana before the day ends", "rule": "sunset", "time": 210.0, "skill": 0.24, "hp": 0.85, "light": "dusk",
			"cues": [[0.4, "THE SUN TOUCHES THE HILLS", ""]],
		}],
		"after": [
			["sanjaya", "As the sun went red Bhima broke his bow, his banner and his armour. Kripa lifted your son onto his own chariot and carried him away.", "shot:two@bhima"],
			["bhima", "Not today, then. But I have made a promise about your thigh, Duryodhana. I will keep it.", "shot:over@bhima to:duryodhana"],
			["dhritarashtra", "He fainted? My son fainted? Tell me that he lives, Sanjaya.", "place:palace shot:throne@dhritarashtra"],
			["sanjaya", "He lives, O King. Tomorrow he will be ashamed, and that will be worse.", "shot:close@sanjaya to:dhritarashtra"],
		],
	},
	{
		"title": "Thunder and Circle", "book": "Bhishma Parva", "verse": "7.7", "gift": "vajrastra",
		"about": "Bhishma sets his army in a great circle. The Pandavas answer with the thunderbolt. A ring of kings closes on Arjuna, and Bhishma comes to their rescue.",
		"before": [
			["sanjaya", "The kings of our side swore together to kill Arjuna, and surrounded him. He called on the weapon of Indra, and there was not one of them, not a horse, not an elephant, without a wound.", "shot:back@arjuna cast:arjuna:indrastra thunder volley_red"],
			["bhishmacharya", "Get behind me, all of you. He is beyond you.", "shot:medium@bhishmacharya to:arjuna"],
			["krishna", "The grandfather comes to save them. He will not be gentle today.", "shot:close@krishna to:arjuna"],
			["arjuna", "All these kings, Vasudeva, and every one of them came to die for another man's quarrel. What holds them together?", "shot:over@arjuna to:krishna"],
			["@", "7.7", "shot:sun@krishna to:arjuna bless:krishna"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "bhishmacharya", "goal": "Break through Bhishma's defence", "rule": "", "skill": 0.12, "hp": 0.78, "light": "noon",
			"cues": [[0.66, "BHISHMA RAISES THE MOUNTAINS", "parvatastra"], [0.33, "BHISHMA CALLS THE FIRE", "agneyastra"]],
		}],
		"after": [
			["sanjaya", "On that day Drona killed Shankha, the third son of Virata, before his father's eyes.", "shot:close@virata light:dusk kneel:virata"],
			["sanjaya", "At night, when the fighting was done, both camps lit lamps and listened to music, and for one hour no one spoke of war.", "place:tent shot:camp_wide light:night rise:bhishmacharya"],
		],
	},
	{
		"title": "The Death of Iravan", "book": "Bhishma Parva", "verse": "8.7", "gift": "",
		"about": "Iravan, Arjuna's son by the Naga princess Ulupi, is killed by a demon's trick. The news reaches Arjuna in the middle of the battle.",
		"before": [
			["sanjaya", "Iravan came with horses the colour of gold and the sea, and cut down the brothers of Shakuni.", "shot:low@iravan cheer"],
			["iravan", "Tell my father I came when he called.", "shot:close@iravan"],
			["sanjaya", "Then the demon Alambusha took the shape of an eagle, and killed him.", "shot:over@alambusha to:iravan raise:alambusha fall:iravan volley thunder"],
			["arjuna", "Govinda, my son is dead, and I was not beside him. What have we won so far? What will any of us have won?", "shot:close@arjuna to:krishna kneel:arjuna"],
			["@", "2.27", "shot:medium@krishna to:arjuna"],
			["krishna", "Grieve tonight, Arjuna. Now Kripa is coming, and he will not wait.", "shot:over@krishna to:arjuna"],
			["@", "8.7", "shot:close@krishna to:arjuna bless:krishna rise:arjuna"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "kripacharya", "goal": "Defeat Kripa, first teacher of the princes", "rule": "", "skill": 0.12, "hp": 0.82, "light": "storm",
			"cues": [[0.5, "\"I GAVE YOU YOUR FIRST BOW, ARJUNA\"", "garudastra"]],
		}],
		"after": [
			["kripacharya", "You fight through your tears. I could never teach anyone that.", "shot:close@kripacharya to:arjuna"],
			["sanjaya", "Bhima avenged his nephew on your sons, O King, and the battle went on after dark. Men called out their own names, so that friends would not kill them.", "shot:field light:night war:fight volley"],
		],
	},
	{
		"title": "The Wind and the Mountain", "guests": ["yudhishthira", "bhima", "nakula", "sahadeva"], "book": "Bhishma Parva", "verse": "9.31", "gift": "",
		"about": "Bhishma has sworn to win or die. Drona meets Arjuna, teacher against pupil, astra against astra.",
		"before": [
			["duryodhana", "Grandfather, eight days! Kill the Pandavas, or stand aside and let Karna do it.", "place:tent light:night shot:council@duryodhana to:bhishmacharya"],
			["bhishmacharya", "Your words are sharper than their arrows. Sleep well. Tomorrow I will fight a battle that men will speak of as long as the earth lasts.", "shot:close@bhishmacharya to:duryodhana"],
			["dronacharya", "Come, Arjuna. Show your old teacher what you remember.", "place:field light:storm shot:low@dronacharya to:arjuna draw:dronacharya"],
			["arjuna", "He put the bow into this hand, Madhava. Now I must lift it against him.", "shot:close@arjuna to:krishna"],
			["@", "9.31", "shot:face@krishna to:arjuna bless:krishna"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "dronacharya", "goal": "Defeat Drona, your teacher", "rule": "", "skill": 0.16, "hp": 0.95, "light": "storm",
			"foe_astras": ["parvatastra", "vayavyastra", "agneyastra", "varunastra", "vajrastra"],
			"cues": [[0.6, "DRONA ANSWERS THE WIND WITH A MOUNTAIN", "parvatastra"], [0.3, "\"GOOD. AGAIN!\"", "vajrastra"]],
		}],
		"after": [
			["sanjaya", "But no one could stop Bhishma. Krishna ran at him a second time, with only a whip in his hand, and Arjuna held him back by the feet.", "shot:walk@krishna to:bhishmacharya go:krishna:3.0 raise:krishna"],
			["arjuna", "Stop, Keshava! You swore not to fight. The burden is mine. I will bring him down.", "shot:over@arjuna to:krishna kneel:arjuna fold:arjuna home:krishna"],
			["sanjaya", "That night the five brothers went unarmed to Bhishma's tent, and asked him how he could be killed.", "place:tent light:night shot:council@bhishmacharya to:arjuna rise:arjuna rise:yudhishthira rise:bhima rise:nakula rise:sahadeva"],
			["bhishmacharya", "I will not raise my bow against Shikhandi, who was born a woman. Put Shikhandi before you, Arjuna, and shoot from behind. Do it soon. I am tired of this.", "shot:close@bhishmacharya to:arjuna"],
		],
	},
	{
		"title": "The Bed of Arrows", "war": {"after": "stand"}, "book": "Bhishma Parva", "verse": "10.34", "gift": "brahmastra",
		"about": "Shikhandi rides in front. Behind Shikhandi stands Arjuna. Bhishma, who can choose the hour of his own death, sees them coming.",
		"before": [
			["arjuna", "When I was small I climbed into his lap, covered in dust, and called him Father. He said: I am not your father, child, I am your father's father. How do I shoot at him, Janardana?", "shot:close@arjuna to:krishna music:sorrow"],
			["krishna", "He has told you how. He is waiting for you to do it.", "shot:over@krishna to:arjuna"],
			["@", "2.22", "shot:medium@krishna to:arjuna bless:krishna"],
			["sanjaya", "Bhishma saw Shikhandi, and laughed, and would not shoot. But against Arjuna he still raised his bow.", "shot:low@shikhandi to:bhishmacharya draw:bhishmacharya"],
			["@", "10.34", "shot:face@krishna to:arjuna"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "bhishmacharya", "goal": "Bring down Bhishma", "rule": "", "falls": true, "skill": 0.15, "hp": 0.92, "light": "dusk",
			"cues": [[0.75, "BHISHMA'S LAST STAND", "brahmastra"], [0.4, "SHIKHANDI RIDES FORWARD: BHISHMA LOWERS HIS BOW", "slow"], [0.15, "\"THESE ARE ARJUNA'S ARROWS, NOT SHIKHANDI'S\"", ""]],
		}],
		"after": [
			["sanjaya", "He fell from his chariot with his head to the east, and his body did not touch the ground. The arrows held him up.", "bed:bhishmacharya music:sorrow shot:bed_high@bhishmacharya"],
			["sanjaya", "The drums stopped. Both armies put down their weapons, and came, and stood around him together.", "shot:field"],
			["bhishmacharya", "My head hangs down. Give me a pillow fit for a warrior.", "shot:bed@bhishmacharya"],
			["sanjaya", "They brought him silk cushions, and he smiled. Arjuna, weeping, shot three arrows into the earth, and Bhishma laid his head on them.", "shot:medium@arjuna to:bhishmacharya draw:arjuna"],
			["bhishmacharya", "I will wait here until the sun turns north. Make peace, Duryodhana. Let the war end with me.", "shot:bed@bhishmacharya pillow kneel:arjuna"],
			["dhritarashtra", "The man who gave up a throne so that my family could sit on it. And I sit on it still, Sanjaya.", "place:palace shot:close@dhritarashtra"],
		],
	},
	{
		"title": "Drona Takes Command", "book": "Drona Parva", "verse": "11.33", "gift": "",
		"about": "Karna enters the war. Drona leads the army, and promises Duryodhana to take Yudhishthira alive.",
		"before": [
			["karna", "While Bhishma led, I swore not to fight. Now he lies on arrows. Bring my chariot.", "shot:chariot@karna"],
			["duryodhana", "Teacher, capture Yudhishthira for me, alive. One more game of dice, and they will go back to the forest.", "place:tent shot:council@duryodhana to:dronacharya"],
			["dronacharya", "I will do it, if you can keep Arjuna away from him.", "shot:close@dronacharya to:duryodhana"],
			["sanjaya", "By afternoon Drona had cut his way to Yudhishthira's chariot, and our men were already shouting that the king was taken.", "place:field shot:red cheer volley_red"],
			["arjuna", "Faster, Madhava! Faster!", "shot:low@arjuna to:dronacharya draw:arjuna"],
			["@", "11.33", "shot:low@krishna to:arjuna raise:krishna volley"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "dronacharya", "goal": "Reach Drona and stop him before sunset", "rule": "sunset", "time": 180.0, "skill": 0.12, "hp": 0.78, "light": "dusk",
			"cues": [[0.5, "DRONA TURNS FROM YUDHISHTHIRA TO YOU", "agneyastra"]],
		}],
		"after": [
			["sanjaya", "He came over a river of blood in his white-horsed chariot, and the air grew dark with his arrows. Drona drew the army back.", "shot:ride@arjuna ride:arjuna:krishna draw:arjuna"],
			["dronacharya", "I told you, Duryodhana. While Arjuna is there, not even the gods can take Yudhishthira.", "shot:medium@dronacharya to:duryodhana rise:dronacharya"],
		],
	},
	{
		"title": "The Sworn Ones", "book": "Drona Parva", "verse": "12.15", "gift": "bhargavastra",
		"about": "Warriors who have sworn to win or die draw Arjuna far from his brother. When he returns, Karna is waiting.",
		"before": [
			["sanjaya", "The princes of Trigarta gave away their goods, said farewell to their families before a sacred fire, and swore not to turn back from Arjuna alive. All morning he fought them in the south.", "shot:low@susharma to:arjuna light:morning cheer raise:susharma"],
			["sanjaya", "Then he heard Bhagadatta's elephant. The old king threw the hook of Vishnu at Arjuna's heart, and Krishna stood up and took it on his own chest. There it became a garland of flowers.", "shot:facing@bhagadatta to:krishna mount:bhagadatta raise:krishna thunder"],
			["arjuna", "You swore only to drive my horses, Varshneya. Why did you take what was meant for me?", "shot:over@arjuna to:krishna"],
			["krishna", "Because it was mine, long ago, and it would not have known you. Look ahead. He is here.", "shot:close@krishna to:arjuna"],
			["karna", "Enough of kings and elephants. Arjuna! You have been looking for me since the day of the tournament.", "shot:low@karna to:arjuna light:dusk"],
			["@", "12.15", "shot:close@krishna to:arjuna"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "karna", "goal": "Defeat Karna", "rule": "", "skill": 0.13, "hp": 0.83, "light": "dusk",
			"foe_astras": ["agneyastra", "suryastra", "nagastra", "vajrastra", "bhargavastra"],
			"cues": [[0.65, "KARNA SUMMONS THE FIRE", "agneyastra"], [0.3, "\"NOT YET, ARJUNA. BUT SOON.\"", "suryastra"]],
		}],
		"after": [
			["sanjaya", "Three of Karna's brothers fell beside him. The armies parted at sunset, covered in dust and blood.", "shot:close@karna to:arjuna"],
			["duryodhana", "You promised me Yudhishthira, teacher. You break your promises.", "place:tent light:night shot:over@duryodhana to:dronacharya"],
			["dronacharya", "Tomorrow I will make a formation that even the gods cannot break. And tomorrow one of their greatest will fall. Only keep Arjuna away.", "shot:table@dronacharya to:duryodhana"],
		],
	},
	{
		"title": "Abhimanyu", "book": "Drona Parva", "verse": "13.27", "gift": "pashupatastra",
		"about": "Drona forms the wheel. Only Arjuna knows the way in and out, and Arjuna has been drawn away. His son, sixteen years old, knows only the way in.",
		"before": [
			["sanjaya", "Drona set the army in a wheel, ring inside ring, each turning against the next. A man who went in would find no way back.", "place:wheel shot:wheel_top@abhimanyu"],
			["yudhishthira", "Child, no one else here can break the wheel. Open it, and we will follow right behind you.", "place:field shot:over@yudhishthira to:abhimanyu"],
			["abhimanyu", "I heard my father tell the way in, before I was born. My mother fell asleep before he told the way out. But I will open it for you.", "shot:close@abhimanyu to:yudhishthira"],
			["sanjaya", "He broke the wheel, O King, laughing. And Jayadratha closed it behind him. For one day, by Shiva's gift, he could hold back all the Pandavas but Arjuna.", "shot:low@jayadratha to:yudhishthira raise:jayadratha volley cheer"],
			["sanjaya", "So the boy was alone.", "place:wheel shot:wheel_in@abhimanyu"],
			["@", "13.27", "place:field shot:medium@krishna to:arjuna"],
		],
		"battles": [{
			"hero": "abhimanyu", "foe": "kripacharya", "goal": "You are Abhimanyu. Break into the wheel", "rule": "", "skill": 0.11, "hp": 0.60, "light": "noon",
			"cues": [[0.5, "\"THIS IS ARJUNA'S SON!\"", ""]],
		}, {
			"hero": "abhimanyu", "foe": "karna", "goal": "You cannot win. Hold out as long as you can", "on_foot": ["abhimanyu"], "rule": "hold", "time": 75.0, "skill": 0.11, "hp": 1.50, "light": "dusk", "quiet": true, "win": "HE STOOD ALONE",
			"lead": [
				["sanjaya", "One by one he drove them back: Drona, Kripa, Karna, Ashwatthama, Duryodhana himself. He killed Lakshmana, Duryodhana's son.", "place:wheel shot:wheel_low@abhimanyu cast:abhimanyu:agneyastra"],
				["karna", "Teacher, I am standing here only because it would be a shame to run. How do we stop this boy?", "shot:close@karna to:dronacharya"],
				["dronacharya", "While he holds a bow, you cannot. Break the bow. Kill the horses. Then all of you, together.", "shot:close@dronacharya to:karna"],
				["abhimanyu", "Come, then. All of you. My father is watching.", "shot:low@abhimanyu to:karna"],
			],
			"cues": [[0.7, "SIX GREAT WARRIORS CLOSE IN", "nagastra"]],
		}],
		"after": [
			["sanjaya", "They cut his bow from behind. They killed his horses and his driver. He fought with a sword, and they broke it. He took up a chariot wheel and ran at Drona, and they broke that too.", "place:wheel music:sorrow shot:wheel_in@abhimanyu last_stand:abhimanyu"],
			["sanjaya", "He was struck down as he rose from the ground. Six great warriors killed one boy, and then they cheered. The birds cried out that it was not right.", "shot:wheel_top@abhimanyu fall:abhimanyu cheer"],
			["arjuna", "Why does no one meet my eyes, Krishna? Where is my son? He always comes out to greet me.", "place:field light:night shot:close@arjuna to:krishna"],
			["@", "2.23", "shot:medium@krishna to:arjuna kneel:arjuna"],
			["arjuna", "Hear me, Hrishikesha. Tomorrow, before the sun sets, I will kill Jayadratha. If I do not, I will walk into the fire.", "shot:low@arjuna to:krishna rise:arjuna thunder"],
			["sanjaya", "That night, in a dream, Krishna led him to the mountain of Shiva, and the god gave him the Pashupata.", "shot:sky trident"],
		],
	},
	{
		"title": "Before the Sun Sets", "book": "Drona Parva", "verse": "14.17", "gift": "vasavishakti",
		"about": "The whole Kaurava army stands between Arjuna and Jayadratha. He has until sunset.",
		"before": [
			["krishna", "Miles of men, Arjuna. Drona at the gate, and Jayadratha behind them all, with Karna, Kripa and Ashwatthama around him.", "shot:red light:morning cheer"],
			["dronacharya", "You will not reach Jayadratha without defeating me first.", "shot:low@dronacharya to:arjuna"],
			["arjuna", "You are my teacher, not my enemy. Give me your blessing, and let me pass.", "shot:medium@arjuna to:dronacharya fold:arjuna"],
			["@", "14.17", "shot:close@krishna to:arjuna light:noon"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "dronacharya", "goal": "Get past Drona. The sun will not wait", "rule": "sunset", "time": 120.0, "skill": 0.17, "hp": 0.60, "light": "noon",
			"cues": [[0.4, "KRISHNA: \"GO ROUND HIM! WE HAVE NO TIME!\"", ""]],
		}, {
			"hero": "arjuna", "foe": "karna", "goal": "Beat Karna before the sun sets", "rule": "sunset", "time": 170.0, "skill": 0.13, "hp": 0.78, "light": "dusk",
			"lead": [
				["sanjaya", "At noon the horses could go no further. Arjuna struck the earth with an arrow and a lake sprang up, and Krishna washed and watered the horses in the middle of the battle, smiling.", "shot:chariot@arjuna light:noon"],
				["sanjaya", "Vikarna fell to Bhima that afternoon, the only one of your sons who had spoken up for Draupadi in the hall. Bhima wept for him.", "shot:close@vikarna light:dusk"],
				["sanjaya", "Bhurishravas had thrown Satyaki down and lifted his sword. Arjuna, from far away, cut off the arm that held it. No law of war allowed it.", "shot:two@bhurishravas to:satyaki raise:bhurishravas kneel:satyaki"],
				["arjuna", "Look at the sun, Keshava. Look how low it is.", "shot:sun@arjuna light:dusk"],
				["sanjaya", "Between Arjuna and Jayadratha stood Karna.", "shot:over@arjuna to:karna draw:karna"],
			],
			"foe_astras": ["suryastra", "agneyastra", "nagastra", "bhargavastra", "vajrastra"],
			"cues": [[0.6, "THE SUN IS SINKING", "suryastra"], [0.25, "THE SKY GROWS DARK", ""]],
		}],
		"after": [
			["sanjaya", "Darkness fell over the sun. Our men threw down their weapons and cheered, and Jayadratha lifted his head to look.", "shot:close@jayadratha light:eclipse cheer"],
			["krishna", "It has not set, Arjuna. It is only hidden. There is the sun. And there is Jayadratha.", "shot:close@krishna to:arjuna raise:krishna light:dusk"],
			["sanjaya", "One arrow took his head from his shoulders, and carried it far away to the lap of his father at prayer.", "shot:low@arjuna draw:arjuna"],
			["sanjaya", "That night no one stopped fighting. By torchlight Ghatotkacha came down on us like a storm, and Karna, with no other way left, threw the spear of Indra that he had been keeping for Arjuna. It can be used only once.", "shot:low@ghatotkacha to:karna light:night war:fight thunder rise:karna cast:karna:vasavishakti raise:ghatotkacha volley_red"],
			["sanjaya", "Old Bahlika, Bhishma's own uncle, fell to Bhima's mace before the dawn.", "shot:medium@bahlika kneel:bahlika"],
			["krishna", "Weep for Ghatotkacha, all of you. But Karna no longer has the spear. Tonight, for the first time, I will sleep.", "shot:medium@krishna to:arjuna"],
		],
	},
	{
		"title": "The Death of the Teacher", "book": "Drona Parva", "verse": "15.5", "gift": "narayanastra",
		"about": "Drona is burning whole armies with divine weapons. While he fights, nothing can stop him. Only one piece of news could make him lay down his bow.",
		"before": [
			["sanjaya", "In the last hour of that night Drona killed Drupada, who had once been his friend, and Virata beside him.", "shot:two@drupada to:virata light:night war:fight kneel:drupada kneel:virata volley_red"],
			["krishna", "He cannot be beaten while he holds a weapon. He would put it down only if he heard that his son was dead.", "shot:over@krishna to:arjuna light:morning"],
			["bhima", "I have just killed an elephant. Its name was Ashwatthama.", "shot:medium@bhima to:krishna dead_elephant:bhima"],
			["arjuna", "No, Govinda. I will have no part in this lie.", "shot:close@arjuna to:krishna"],
			["dronacharya", "Then stand and fight me, best of my pupils. One last lesson.", "shot:low@dronacharya to:arjuna draw:dronacharya"],
			["@", "15.5", "shot:close@krishna to:arjuna bless:krishna"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "dronacharya", "goal": "Hold Drona, your teacher, one last time", "rule": "", "skill": 0.13, "hp": 0.80, "light": "morning",
			"cues": [[0.7, "DRONA LOOSES THE WEAPON OF BRAHMA", "brahmastra"], [0.35, "\"I TAUGHT YOU WELL\"", "vajrastra"]],
		}, {
			"hero": "arjuna", "foe": "ashwatthama", "goal": "Withstand Ashwatthama's rage", "rule": "", "skill": 0.13, "hp": 0.72, "light": "storm",
			"foe_astras": ["narayanastra", "agneyastra", "suryastra", "nagastra", "vajrastra"],
			"lead": [
				["dronacharya", "Yudhishthira, you have never told a lie. Is my son dead?", "shot:close@dronacharya to:yudhishthira light:morning"],
				["yudhishthira", "Ashwatthama is dead...", "shot:face@yudhishthira to:dronacharya"],
				["sanjaya", "\"...the elephant,\" he said, too softly to be heard. His chariot had always floated a hand above the earth. In that moment it came down.", "shot:chariot@arjuna quake"],
				["sanjaya", "Drona laid down his bow, sat down, and closed his eyes. Dhrishtadyumna cut off his head, while Arjuna cried out to him to stop.", "shot:over@dhrishtadyumna to:dronacharya kneel:dronacharya fold:dronacharya music:sorrow"],
				["ashwatthama", "They killed my father while he sat unarmed. I have a weapon that he gave me, the weapon of Narayana. Let them all burn.", "shot:low@ashwatthama to:arjuna fall:dronacharya light:storm thunder"],
			],
			"cues": [[0.85, "THE WEAPON OF NARAYANA", "narayanastra"], [0.4, "\"FOR MY FATHER!\"", "agneyastra"]],
		}],
		"after": [
			["krishna", "Put down your weapons! All of you, get down from your chariots! It strikes only those who fight it!", "shot:low@krishna raise:krishna fire_red"],
			["sanjaya", "They obeyed. Only Bhima would not, and the fire closed round him, until Krishna and Arjuna pulled him down by force. Then the weapon passed over them, and was gone.", "shot:sky afoot kneel:arjuna kneel:bhima"],
			["duryodhana", "Use it again, Ashwatthama!", "shot:medium@duryodhana to:ashwatthama rise:ashwatthama"],
			["ashwatthama", "It cannot be used twice. It would turn on us.", "shot:close@ashwatthama to:duryodhana"],
		],
	},
	{
		"title": "Karna Commands", "book": "Karna Parva", "verse": "16.21", "gift": "",
		"about": "Karna leads the army at last. Ashwatthama, still burning for his father, comes looking for Arjuna.",
		"before": [
			["duryodhana", "Bhishma and Drona loved the Pandavas, and held back. You never will. The army is yours, my friend.", "shot:over@duryodhana to:karna"],
			["karna", "I have waited for this all my life.", "shot:low@karna to:duryodhana cheer conch"],
			["ashwatthama", "First he is mine. Arjuna, you stood there while they killed my father.", "shot:medium@ashwatthama to:arjuna"],
			["arjuna", "I did. I will carry it always.", "shot:close@arjuna to:ashwatthama"],
			["@", "16.21", "shot:low@krishna to:arjuna"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "ashwatthama", "goal": "Defeat Ashwatthama", "rule": "", "skill": 0.10, "hp": 0.72, "light": "noon",
			"foe_astras": ["agneyastra", "nagastra", "suryastra", "bhargavastra", "vajrastra"],
			"cues": [[0.7, "ARROWS COME FROM EVERY SIDE", "bhargavastra"], [0.3, "ASHWATTHAMA WILL NOT YIELD", "agneyastra"]],
		}],
		"after": [
			["sanjaya", "His horses bolted with him, O King, or one of them would have died there.", "shot:chariot@ashwatthama"],
			["sanjaya", "On the other side Karna caught Nakula with the end of his bow round his neck, and let him go.", "shot:two@karna to:nakula"],
			["karna", "Go home, child. Do not fight men who are stronger than you.", "shot:close@karna to:nakula"],
			["sanjaya", "He had promised Kunti, his mother and theirs, to spare all of her sons but Arjuna. Nakula did not know it. He only wondered why he was alive.", "shot:close@nakula to:karna light:dusk"],
			["karna", "Tomorrow, Duryodhana. Give me Shalya to drive my horses, and tomorrow there will be only one of us.", "shot:low@karna to:arjuna"],
		],
	},
	{
		"title": "Karna and Arjuna", "book": "Karna Parva", "verse": "17.20", "gift": "brahmashirsha",
		"about": "Two brothers who do not know that they are brothers, or only one of them does. The gods gather in the sky to watch.",
		"before": [
			["sanjaya", "That morning Bhima met Dushasana, who had dragged Draupadi by her hair, and kept the terrible vow that he had made that day.", "shot:low@dushasana light:morning thunder"],
			["karna", "If I die today, Shalya, what will you do?", "shot:over@karna to:shalya"],
			["arjuna", "And if I die today, Madhusudana? What will you do?", "shot:over@arjuna to:krishna light:noon"],
			["krishna", "The sun may fall from the sky, Arjuna, before Karna kills you. But be careful. I have never seen his equal.", "shot:close@krishna to:arjuna"],
			["sanjaya", "Then the two white-horsed chariots came together, and both armies stood still, and the gods gathered in the sky to see.", "shot:two@arjuna to:karna light:dusk war:stand conch draw:arjuna draw:karna"],
			["@", "17.20", "shot:medium@krishna to:arjuna war:charge"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "karna", "goal": "Defeat Karna", "drivers": {"karna": "shalya"}, "rule": "", "falls": true, "skill": 0.12, "hp": 0.82, "light": "dusk",
			"foe_astras": ["nagastra", "bhargavastra", "suryastra", "agneyastra", "vajrastra"],
			"cues": [[0.8, "THE SERPENT ARROW! KRISHNA PRESSES THE CHARIOT DOWN", "nagastra"], [0.5, "KARNA CALLS THE WEAPON OF PARASHURAMA", "bhargavastra"], [0.22, "THE EARTH SWALLOWS KARNA'S WHEEL", "slow"]],
		}],
		"after": [
			["karna", "Wait, Arjuna! My wheel is stuck fast. Remember the laws of war, and let me lift it.", "rise:karna stuck:karna kneel:karna shot:wheel_stuck@karna music:sorrow"],
			["krishna", "Where was the law, Karna, when Draupadi was dragged into the hall? Where was it when six of you killed Abhimanyu?", "shot:low@krishna to:karna"],
			["sanjaya", "Karna hung his head. He reached for the weapon of Brahma, and the words would not come to him, as his teacher had foretold.", "shot:close@karna to:arjuna"],
			["sanjaya", "Then Arjuna's arrow flew.", "shot:low@arjuna to:karna draw:arjuna"],
			["sanjaya", "A light rose from his body, and went into the sun.", "rise:karna fall:karna shot:wheel_stuck@karna soul:karna"],
			["dhritarashtra", "Karna too. Then there is no one left to stand between my son and the end.", "place:palace shot:throne@dhritarashtra"],
		],
	},
	{
		"title": "The Lake and the Mace", "war": {"after": "over"}, "book": "Shalya Parva", "verse": "18.78", "gift": "",
		"about": "Shalya falls to Yudhishthira, and Shakuni to Sahadeva. Of eleven armies four men are left. Duryodhana hides beneath a lake, and Bhima has come for him.",
		"before": [
			["sanjaya", "Chekitana of the Vrishnis, who had fought for the Pandavas since the first morning, fell to Duryodhana's lance. It was the last blow your son's army struck.", "shot:two@chekitana to:duryodhana fall:chekitana thunder"],
			["sanjaya", "Shalya led us for half a day, until Yudhishthira's spear found him. Shakuni, who threw the dice, fell to Sahadeva.", "shot:two@shakuni to:shalya fall:shalya volley"],
			["sanjaya", "By a spell your son turned the water solid, O King, and lay down to rest at the bottom of the lake. Hunters told the Pandavas.", "lake war:over shot:lake@bhima"],
			["yudhishthira", "Come out, Duryodhana! Choose any one of us, and any weapon. If you win, the kingdom is yours.", "shot:medium@yudhishthira to:duryodhana"],
			["duryodhana", "I will fight you all, one after another. But I choose the mace.", "emerge:duryodhana shot:lake@duryodhana to:bhima"],
			["krishna", "What have you promised him, Yudhishthira? He has struck an iron statue of Bhima with that mace for thirteen years!", "shot:close@krishna to:yudhishthira"],
			["bhima", "Let him come. Remember the hall, Duryodhana. Remember where you told Draupadi to sit.", "shot:over@bhima to:duryodhana"],
			["duryodhana", "I remember it well. I would say it again.", "shot:low@duryodhana to:bhima"],
			["@", "18.78", "shot:two@bhima to:duryodhana"],
		],
		"battles": [{
			"hero": "bhima", "foe": "duryodhana", "peace": true, "goal": "Keep Bhima's vow: strike the thighs, and end the war", "rule": "", "falls": true, "skill": 0.20, "hp": 0.88, "light": "dusk",
			"cues": [[0.6, "BALARAMA WATCHES HIS TWO PUPILS", ""], [0.3, "KRISHNA SLAPS HIS THIGH. BHIMA SEES IT", ""]],
		}],
		"after": [
			["duryodhana", "You broke the law of the mace, Bhima. I ruled the earth. I die in battle, like a king. You will live on, in an empty world.", "lake music:sorrow shot:bed_high@duryodhana"],
			["sanjaya", "Flowers fell on him from the sky, and the Pandavas hung their heads.", "shot:two@bhima to:duryodhana"],
			["krishna", "Bhishma, Drona, Karna, Duryodhana: none of them could have been beaten in a fair fight. I carry that, for your sake. It is evening. Let us rest.", "shot:close@krishna to:bhima"],
			["dhritarashtra", "A hundred sons, Sanjaya. I had a hundred sons.", "place:palace shot:close@dhritarashtra"],
			["sanjaya", "So ended the eighteenth day. But not the war. Three men on our side were still alive.", "place:field light:night shot:field"],
		],
	},
	{
		"title": "The Last Astra", "book": "Sauptika Parva", "verse": "2.63", "gift": "", "epilogue": true,
		"about": "In the night, Ashwatthama murders the sleeping camp. In the morning the brothers find him by the Ganga, and he picks up a blade of grass.",
		"before": [
			["sanjaya", "He sat awake under a tree, O King, and saw an owl kill the sleeping crows. Then he knew what he would do.", "shot:close@ashwatthama"],
			["sanjaya", "In the Pandava camp the five sons of Draupadi had gone to rest, believing that the war was over.", "shot:sons@sutasoma rise:prativindhya rise:sutasoma rise:shrutakarma rise:shatanika rise:shrutasena"],
			["sanjaya", "Kripa and Kritavarma stood at the gate, and let no one out.", "shot:low@kritavarma"],
			["sanjaya", "He went into the camp in the dark. He killed Dhrishtadyumna, and Shikhandi, and the five young sons of Draupadi in their beds.", "camp music:sorrow shot:camp@arjuna"],
			["draupadi", "My sons were asleep. They were only asleep. Bring me the jewel from his forehead, or I will not rise from this ground.", "shot:camp@arjuna"],
			["ashwatthama", "My father taught me one word that needs no bow. A blade of grass will carry it. Let there be no Pandavas!", "shot:low@ashwatthama to:arjuna raise:ashwatthama thunder"],
			["krishna", "The Brahmashirsha! Arjuna, the weapon Drona gave you! Now!", "shot:close@krishna to:arjuna raise:krishna"],
			["@", "2.63", "shot:face@krishna to:arjuna"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "ashwatthama", "peace": true, "goal": "End it. Stop Ashwatthama", "on_foot": ["ashwatthama"], "rule": "", "skill": 0.13, "hp": 0.80, "light": "night",
			"foe_astras": ["brahmashirsha", "agneyastra", "nagastra", "bhargavastra", "suryastra"],
			"cues": [[0.85, "\"LET THERE BE NO PANDAVAS!\"", "brahmashirsha"], [0.4, "THE SAGES STAND BETWEEN THE FIRES", "agneyastra"]],
		}],
		"after": [
			["vyasa", "Two such weapons will burn the world. Call them back, both of you!", "fires rise:ashwatthama shot:fires@arjuna"],
			["sanjaya", "Arjuna called his back. Ashwatthama did not know how. He turned it on the unborn children of the Pandavas.", "shot:low@ashwatthama to:arjuna kneel:ashwatthama fires_end thunder"],
			["krishna", "The child will die, and I will give him life again. But you, Ashwatthama, will walk the earth for three thousand years, alone, and no one will speak to you.", "shot:over@krishna to:ashwatthama bless:krishna"],
			["draupadi", "Let him live. Take the jewel, and let him go. His mother should not weep as I am weeping.", "shot:close@ashwatthama to:arjuna music:sorrow"],
			["kunti", "Weep for Karna also, my sons. He was my first child, born of the sun. I put him on the river in a basket. He was your brother.", "shot:field light:morning"],
			["arjuna", "My brother. Janardana, you knew. I killed my brother, and you knew.", "shot:close@arjuna to:krishna kneel:arjuna"],
			["gandhari", "You could have stopped it, Krishna. As my hundred sons destroyed one another, so will the sons of your own house.", "shot:medium@krishna"],
			["krishna", "I know, mother. Let it be so.", "shot:close@krishna fold:krishna"],
			["yudhishthira", "We have won, Krishna. Look at it. This victory feels like defeat.", "shot:over@yudhishthira to:krishna rise:arjuna"],
			["sanjaya", "He was crowned in Hastinapura. Bhishma, on his bed of arrows, taught him how a king should live, and when the sun turned north he closed his eyes. The child was born, and they named him Parikshit.", "shot:crowned@yudhishthira throne:yudhishthira war:stand cheer conch conch:krishna music:story"],
			["sanjaya", "I have told you all of it, O King. What was said on that field between Krishna and Arjuna I remember, and remember again, and every time my hair stands on end.", "place:palace shot:sight@sanjaya"],
			["@", "18.78", "shot:hall@sanjaya"],
		],
	},
]


const VERSE_VOICES := {
	"1.1": "dhritarashtra", "1.47": "", "11.12": "sanjaya", "11.35": "sanjaya", "18.78": "sanjaya",
	"1.32": "arjuna", "2.4": "arjuna", "2.7": "arjuna", "3.1": "arjuna", "6.34": "arjuna", "11.3": "arjuna", "11.16": "arjuna", "11.19": "arjuna", "11.28": "arjuna", "11.24": "arjuna", "11.25": "arjuna", "11.26": "arjuna", "11.27": "arjuna", "11.29": "arjuna", "11.30": "arjuna", "11.45": "arjuna",
	"11.31": "arjuna", "11.36": "arjuna", "11.40": "arjuna", "11.41": "arjuna", "11.42": "arjuna", "11.46": "arjuna", "11.51": "arjuna", "18.73": "arjuna",
}


static func label(i: int) -> String:
	return "AFTER THE WAR" if DAYS[i].has("epilogue") else "DAY %d" % (i + 1)


## Who says a verse of the Gita. All but a few of those shown are Krishna's own words.
static func verse_voice(ref: String) -> String:
	return VERSE_VOICES.get(ref, "krishna")


## The words that are heard in a line.
static func heard(l: Array, english := "") -> String:
	return SPOKEN.get(l[1], english) if l[0] == "@" else l[1]


## The name of a line's voice file: by its words, so that a scene can grow without mixing them up.
static func voice_file(speaker: String, words: String) -> String:
	return "story_%s_%s" % [speaker, words.md5_text().left(8)]


static func portrait(who: String) -> Texture2D:
	var path := "res://assets/icons/portrait_%s.png" % who
	return load(path) if ResourceLoader.exists(path) else null
