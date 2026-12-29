class_name WarDays
extends RefCounted
## The eighteen days of Kurukshetra and what came after, following the Mahabharata's war books.
##
## A day: `before` and `after` are story lines [speaker, words, direction]; a line ["@", "2.47"] shows
## that verse of the Gita. Directions are explained in cutscene.gd. `verse` is the day's own verse, from the chapter with the day's number. `gift` is the
## astra won. `battles` are fought in order:
##   hero, foe      who fights (the mace duel when the hero is Bhima); `as` renames the hero
##   goal           told to the player
##   rule           "" win the duel, "hold" stay alive until the clock runs out, "sunset" win before it does
##   falls          the foe really falls here; otherwise they withdraw alive, as the epic tells it
##   skill, hp      how well the foe fights on Normal (0..1), and their health against the usual
##   light          morning, noon, dusk, storm or night
##   cues           [foe's health left, words, what happens]: "slow", or an astra the foe calls at once
##   lead           story lines told before a second or third battle

const READY := 5  # days that can be played; the rest are written, and still to be directed and tested

const FIRST_ASTRAS := ["agneyastra", "varunastra", "indrastra", "vayavyastra", "parvatastra"]

const NAMES := {
	"sanjaya": "Sanjaya", "krishna": "Krishna", "yudhishthira": "Yudhishthira", "abhimanyu": "Abhimanyu", "vyasa": "Vyasa",
	"arjuna": "Arjuna", "karna": "Karna", "bhishmacharya": "Bhishma", "dronacharya": "Drona", "kripacharya": "Kripa",
	"ashwatthama": "Ashwatthama", "bhima": "Bhima", "duryodhana": "Duryodhana", "nakula": "Nakula", "sahadeva": "Sahadeva",
	"dhritarashtra": "Dhritarashtra",
}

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
	"4.42": "With the sword of knowledge, cut through this doubt in your heart, born of not knowing. Take your stand in yoga. Rise, Bharata!",
	"1.32": "I do not want victory, Krishna, nor a kingdom, nor its joys. What use is a kingdom to us, Govinda? What use are pleasures, or life itself?",
	"2.4": "How can I shoot at Bhishma and at Drona, Madhusudana? They deserve my reverence, destroyer of foes, not my arrows.",
	"2.7": "My mind no longer knows what is right. Tell me clearly what is better. I am your student. I have come to you. Teach me.",
	"3.1": "If you hold understanding higher than action, Janardana, why do you drive me to this terrible deed, Keshava?",
	"11.3": "You are all that you say you are, supreme Lord. And yet, Purushottama, I long to see it: your form as Lord of all.",
	"11.8": "You cannot see me with these eyes of yours. I give you a divine eye. Now look upon my power.",
	"11.16": "I see you everywhere, endless in form: so many arms, so many mouths and eyes! I find no end to you, no middle, no beginning, Vishveshvara, whose body is the universe.",
	"11.19": "Without beginning, without end, your arms past counting, the sun and the moon your eyes, your mouth a blazing fire. You scorch the whole universe with your light.",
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
		"title": "The Song of the Lord", "book": "Bhishma Parva", "verse": "1.47", "gift": "suryastra",
		"about": "Two armies wait on the field of Kurukshetra. Between them, Arjuna sees who he must fight, and lays down his bow.",
		"before": [
			["dhritarashtra", "How quiet the palace is. Have they all gone to the field, Sanjaya?", "place:palace shot:hall"],
			["sanjaya", "All of them, O King. Your sons, and your brother's sons.", "shot:close@sanjaya"],
			["dhritarashtra", "Vyasa offered my blind eyes sight for this war. I refused. I will not watch my family die. He gave it to you. See for me.", "shot:throne@dhritarashtra"],
			["@", "1.1", "shot:close@dhritarashtra"],
			["sanjaya", "I see it as if I stood there, O King. Eleven armies for your sons. Seven for the sons of Pandu.", "shot:sight@sanjaya"],
			["sanjaya", "Each waits for the other to begin.", "place:field shot:field cheer"],
			["sanjaya", "Before the first arrow, Yudhishthira put down his weapons and walked alone into our ranks. He touched the feet of Bhishma, of Drona and of Kripa, and asked their leave to fight them. They blessed him.", "shot:two@yudhishthira to:bhishmacharya go:yudhishthira:4.4 fold:yudhishthira light:morning"],
			["arjuna", "Achyuta, drive my chariot between the two armies. Let me see who has come to die here.", "shot:over@arjuna to:krishna home:yudhishthira"],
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
			["@", "11.28", "shot:form_river@arjuna devour"],
			["@", "11.31", "shot:form_arjuna@arjuna fold:arjuna"],
			["@", "11.32", "shot:form_wide@arjuna fold:arjuna thunder quake"],
			["@", "11.33", "shot:form_hands@arjuna fold:arjuna"],
			["@", "11.41", "shot:form_side@arjuna fold:arjuna"],
			["@", "11.42", "shot:form_arjuna@arjuna fold:arjuna"],
			["@", "11.46", "shot:form_face@arjuna fold:arjuna"],
			["@", "11.51", "place:field shot:over@arjuna to:krishna fold:arjuna"],
			["@", "18.66", "shot:close@krishna to:arjuna bless:krishna"],
			["@", "18.73", "shot:close@arjuna to:krishna rise:arjuna"],
			["sanjaya", "Arjuna took up his bow. The conches sounded, and the sky shook.", "shot:low@arjuna light:morning conch cheer draw:arjuna"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "bhishmacharya", "goal": "Hold your own against Bhishma until he turns away", "rule": "", "skill": 0.06, "hp": 0.62, "light": "morning",
			"cues": [[0.5, "BHISHMA SMILES: \"WELL SHOT, CHILD\"", ""]],
		}],
		"after": [
			["bhishmacharya", "Child, I taught you to walk. It is good to see how well you stand.", "shot:close@bhishmacharya rise:bhishmacharya"],
			["sanjaya", "But the first day was Bhishma's. Young Uttara, prince of Virata, fell to Shalya, and his brother Shveta fell to Bhishma. The Pandavas went to their tents in grief.", "shot:field light:dusk"],
		],
	},
	{
		"title": "The Heron and the Patriarch", "book": "Bhishma Parva", "verse": "2.38", "gift": "nagastra",
		"about": "The Pandavas draw up in the shape of a great heron. Arjuna sets out to stop Bhishma, and the two are so evenly matched that both armies stand and watch.",
		"before": [
			["yudhishthira", "Yesterday he burned through us like fire through dry grass. If no one stops the grandfather, there will be no army left to lead.", "shot:medium@yudhishthira to:arjuna"],
			["arjuna", "Take me to him, Krishna.", "shot:close@arjuna to:krishna"],
			["krishna", "Then look well, Arjuna. That is the chariot with the palm-tree banner. No one has ever beaten the man who stands in it.", "shot:chariot@bhishmacharya"],
			["@", "2.38"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "bhishmacharya", "goal": "Drive Bhishma back", "rule": "", "skill": 0.16, "hp": 0.78, "light": "noon",
			"cues": [[0.6, "BOTH ARMIES STOP TO WATCH", ""], [0.3, "BHISHMA CALLS THE WATERS", "varunastra"]],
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
			["duryodhana", "Grandfather, you love the Pandavas. If you will not fight them, tell me, and I will send for Karna.", "shot:medium@duryodhana"],
			["bhishmacharya", "I have told you many times that they cannot be beaten. But today I will do what an old man can. Watch.", "shot:close@bhishmacharya"],
			["sanjaya", "He was everywhere at once, O King. Wherever they looked, they saw Bhishma. And Arjuna's arrows were gentle, for he could not forget whose lap he had sat in.", "shot:sky volley_red cast:bhishmacharya:agneyastra"],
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
			["duryodhana", "All the elephants, against one man. Go!", "shot:low@duryodhana"],
			["sanjaya", "Bhima jumped down from his chariot with his mace, O King, and walked among the elephants like Indra among the mountains. They fell, and those that did not fall ran, and trampled our own men.", "shot:walk@bhima go:bhima:1.4 quake strike:bhima:quake"],
			["bhima", "Duryodhana! I have carried thirteen years of anger to this field. Come and take your share of it.", "shot:close@bhima"],
			["@", "4.42"],
		],
		"battles": [{
			"hero": "bhima", "foe": "duryodhana", "goal": "Beat Duryodhana back with the mace", "rule": "", "skill": 0.16, "hp": 0.8, "light": "noon",
			"cues": [[0.5, "\"I LEARNED THE MACE FROM BALARAMA HIMSELF!\"", ""]],
		}],
		"after": [
			["sanjaya", "Eight of your sons died by Bhima's hand that day, O King.", "shot:back@bhima"],
			["yudhishthira", "Come here, brother. Tonight the whole camp is saying your name.", "shot:medium@yudhishthira to:bhima"],
			["nakula", "Eight in one day! Leave some of the war for us.", "shot:close@nakula to:bhima"],
			["sanjaya", "At dusk Ghatotkacha, Bhima's giant son, filled the field with illusions, and Bhishma called our army back to camp.", "shot:field light:night"],
		],
	},
	{
		"title": "The Teacher's Son", "book": "Bhishma Parva", "verse": "5.18", "gift": "garudastra",
		"about": "Ashwatthama, only son of Drona, comes against Arjuna. They grew up under the same teacher.",
		"before": [
			["ashwatthama", "Arjuna! My father always said that you were his best pupil. Let us find out whether he was right.", "shot:low@ashwatthama"],
			["arjuna", "You are my teacher's son, and dear to him. I would rather not hurt you.", "shot:close@arjuna"],
			["ashwatthama", "Then you will lose.", "shot:face@ashwatthama draw:ashwatthama"],
			["@", "5.18"],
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
			["bhima", "Hold the horses here, charioteer. I will be back when I have finished."],
			["sanjaya", "He went in on foot with his mace, and our army closed behind him. Dhrishtadyumna found his chariot empty, and wept, and followed the path of broken elephants to find him."],
			["duryodhana", "He is one man, on foot! Must I do everything myself?"],
			["@", "6.5"],
		],
		"battles": [{
			"hero": "bhima", "foe": "duryodhana", "goal": "Defeat Duryodhana before the day ends", "rule": "sunset", "time": 210.0, "skill": 0.32, "hp": 0.9, "light": "dusk",
			"cues": [[0.4, "THE SUN TOUCHES THE HILLS", ""]],
		}],
		"after": [
			["sanjaya", "As the sun went red Bhima broke his bow, his banner and his armour. Your son fainted, O King, and Kripa lifted him onto his own chariot and carried him away."],
			["bhima", "Not today, then. But I have made a promise about your thigh, Duryodhana. I will keep it."],
		],
	},
	{
		"title": "Thunder and Circle", "book": "Bhishma Parva", "verse": "7.7", "gift": "vajrastra",
		"about": "Bhishma sets his army in a great circle. The Pandavas answer with the thunderbolt. A ring of kings closes on Arjuna, and Bhishma comes to their rescue.",
		"before": [
			["sanjaya", "The kings of our side swore together to kill Arjuna, and surrounded him. He called on the weapon of Indra, and there was not one of them, not a horse, not an elephant, without a wound."],
			["bhishmacharya", "Get behind me, all of you. He is beyond you."],
			["krishna", "The grandfather comes to save them. He will not be gentle today."],
			["@", "7.7"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "bhishmacharya", "goal": "Break through Bhishma's defence", "rule": "", "skill": 0.36, "hp": 1.0, "light": "noon",
			"cues": [[0.66, "BHISHMA RAISES THE MOUNTAINS", "parvatastra"], [0.33, "BHISHMA CALLS THE FIRE", "agneyastra"]],
		}],
		"after": [
			["sanjaya", "On that day Drona killed Shankha, the third son of Virata, before his father's eyes."],
			["sanjaya", "At night, when the fighting was done, both camps lit lamps and listened to music, and for one hour no one spoke of war."],
		],
	},
	{
		"title": "The Death of Iravan", "book": "Bhishma Parva", "verse": "8.7", "gift": "",
		"about": "Iravan, Arjuna's son by the Naga princess Ulupi, is killed by a demon's trick. The news reaches Arjuna in the middle of the battle.",
		"before": [
			["sanjaya", "Iravan came with horses the colour of gold and the sea, and cut down the brothers of Shakuni. Then the demon Alambusha took the shape of an eagle, and killed him."],
			["arjuna", "Krishna, I have sons in this war as well. What have we won so far? What will any of us have won?"],
			["krishna", "Grieve tonight, Arjuna. Now Kripa is coming, and he will not wait."],
			["@", "8.7"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "kripacharya", "goal": "Defeat Kripa, first teacher of the princes", "rule": "", "skill": 0.42, "hp": 1.05, "light": "storm",
			"cues": [[0.5, "\"I GAVE YOU YOUR FIRST BOW, ARJUNA\"", "garudastra"]],
		}],
		"after": [
			["kripacharya", "You fight through your tears. I could never teach anyone that."],
			["sanjaya", "Bhima avenged his nephew on your sons, O King, and the battle went on after dark. Men called out their own names, so that friends would not kill them."],
		],
	},
	{
		"title": "The Wind and the Mountain", "book": "Bhishma Parva", "verse": "9.31", "gift": "",
		"about": "Bhishma has sworn to win or die. Drona meets Arjuna, teacher against pupil, astra against astra.",
		"before": [
			["duryodhana", "Grandfather, eight days! Kill the Pandavas, or stand aside and let Karna do it."],
			["bhishmacharya", "Your words are sharper than their arrows. Sleep well. Tomorrow I will fight a battle that men will speak of as long as the earth lasts."],
			["dronacharya", "Come, Arjuna. Show your old teacher what you remember."],
			["@", "9.31"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "dronacharya", "goal": "Defeat Drona, your teacher", "rule": "", "skill": 0.45, "hp": 1.05, "light": "storm",
			"foe_astras": ["parvatastra", "vayavyastra", "agneyastra", "varunastra", "vajrastra"],
			"cues": [[0.6, "DRONA ANSWERS THE WIND WITH A MOUNTAIN", "parvatastra"], [0.3, "\"GOOD. AGAIN!\"", "vajrastra"]],
		}],
		"after": [
			["sanjaya", "But no one could stop Bhishma. Krishna ran at him a second time, with only a whip in his hand, and Arjuna held him back by the feet."],
			["sanjaya", "That night the five brothers went unarmed to Bhishma's tent, and asked him how he could be killed."],
			["bhishmacharya", "I will not raise my bow against Shikhandi, who was born a woman. Put Shikhandi before you, Arjuna, and shoot from behind. Do it soon. I am tired of this."],
		],
	},
	{
		"title": "The Bed of Arrows", "book": "Bhishma Parva", "verse": "10.34", "gift": "brahmastra",
		"about": "Shikhandi rides in front. Behind Shikhandi stands Arjuna. Bhishma, who can choose the hour of his own death, sees them coming.",
		"before": [
			["arjuna", "When I was small I climbed into his lap, covered in dust, and called him Father. He said: I am not your father, child, I am your father's father. How do I shoot at him?"],
			["krishna", "He has told you how. He is waiting for you to do it."],
			["sanjaya", "Bhishma saw Shikhandi, and laughed, and would not shoot. But against Arjuna he still raised his bow."],
			["@", "10.34"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "bhishmacharya", "goal": "Bring down Bhishma", "rule": "", "falls": true, "skill": 0.5, "hp": 1.25, "light": "dusk",
			"cues": [[0.75, "BHISHMA'S LAST STAND", "brahmastra"], [0.4, "SHIKHANDI RIDES FORWARD: BHISHMA LOWERS HIS BOW", "slow"], [0.15, "\"THESE ARE ARJUNA'S ARROWS, NOT SHIKHANDI'S\"", ""]],
		}],
		"after": [
			["sanjaya", "He fell from his chariot with his head to the east, and his body did not touch the ground. The arrows held him up."],
			["bhishmacharya", "My head hangs down. Give me a pillow fit for a warrior."],
			["sanjaya", "They brought him silk cushions, and he smiled. Arjuna, weeping, shot three arrows into the earth, and Bhishma laid his head on them."],
			["bhishmacharya", "I will wait here until the sun turns north. Make peace, Duryodhana. Let the war end with me."],
		],
	},
	{
		"title": "Drona Takes Command", "book": "Drona Parva", "verse": "11.33", "gift": "",
		"about": "Karna enters the war. Drona leads the army, and promises Duryodhana to take Yudhishthira alive.",
		"before": [
			["karna", "While Bhishma led, I swore not to fight. Now he lies on arrows. Bring my chariot."],
			["duryodhana", "Teacher, capture Yudhishthira for me, alive. One more game of dice, and they will go back to the forest."],
			["dronacharya", "I will do it, if you can keep Arjuna away from him."],
			["sanjaya", "By afternoon Drona had cut his way to Yudhishthira's chariot, and our men were already shouting that the king was taken."],
			["arjuna", "Faster, Krishna!"],
			["@", "11.33"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "dronacharya", "goal": "Reach Drona and stop him before sunset", "rule": "sunset", "time": 180.0, "skill": 0.46, "hp": 1.0, "light": "dusk",
			"cues": [[0.5, "DRONA TURNS FROM YUDHISHTHIRA TO YOU", "agneyastra"]],
		}],
		"after": [
			["sanjaya", "He came over a river of blood in his white-horsed chariot, and the air grew dark with his arrows. Drona drew the army back."],
			["dronacharya", "I told you, Duryodhana. While Arjuna is there, not even the gods can take Yudhishthira."],
		],
	},
	{
		"title": "The Sworn Ones", "book": "Drona Parva", "verse": "12.15", "gift": "bhargavastra",
		"about": "Warriors who have sworn to win or die draw Arjuna far from his brother. When he returns, Karna is waiting.",
		"before": [
			["sanjaya", "The princes of Trigarta gave away their goods, said farewell to their families before a sacred fire, and swore not to turn back from Arjuna alive. All morning he fought them in the south."],
			["sanjaya", "Then he heard Bhagadatta's elephant. The old king threw the hook of Vishnu at Arjuna's heart, and Krishna stood up and took it on his own chest. There it became a garland of flowers."],
			["karna", "Enough of kings and elephants. Arjuna! You have been looking for me since the day of the tournament."],
			["@", "12.15"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "karna", "goal": "Defeat Karna", "rule": "", "skill": 0.5, "hp": 1.0, "light": "dusk",
			"foe_astras": ["agneyastra", "suryastra", "nagastra", "vajrastra", "bhargavastra"],
			"cues": [[0.65, "KARNA SUMMONS THE FIRE", "agneyastra"], [0.3, "\"NOT YET, ARJUNA. BUT SOON.\"", "suryastra"]],
		}],
		"after": [
			["sanjaya", "Three of Karna's brothers fell beside him. The armies parted at sunset, covered in dust and blood."],
			["duryodhana", "You promised me Yudhishthira, teacher. You break your promises."],
			["dronacharya", "Tomorrow I will make a formation that even the gods cannot break. And tomorrow one of their greatest will fall. Only keep Arjuna away."],
		],
	},
	{
		"title": "Abhimanyu", "book": "Drona Parva", "verse": "13.27", "gift": "pashupatastra",
		"about": "Drona forms the wheel. Only Arjuna knows the way in and out, and Arjuna has been drawn away. His son, sixteen years old, knows only the way in.",
		"before": [
			["yudhishthira", "Child, no one else here can break the wheel. Open it, and we will follow right behind you."],
			["abhimanyu", "I heard my father tell the way in, before I was born. My mother fell asleep before he told the way out. But I will open it for you."],
			["sanjaya", "He broke the wheel, O King, laughing. And Jayadratha closed it behind him. For one day, by Shiva's gift, he could hold back all the Pandavas but Arjuna."],
			["sanjaya", "So the boy was alone."],
			["@", "13.27"],
		],
		"battles": [{
			"hero": "arjuna", "as": "Abhimanyu", "foe": "kripacharya", "goal": "You are Abhimanyu. Break into the wheel", "rule": "", "skill": 0.4, "hp": 0.75, "light": "noon",
			"cues": [[0.5, "\"THIS IS ARJUNA'S SON!\"", ""]],
		}, {
			"hero": "arjuna", "as": "Abhimanyu", "foe": "karna", "goal": "You cannot win. Hold out as long as you can", "rule": "hold", "time": 75.0, "skill": 0.62, "hp": 1.5, "light": "dusk", "quiet": true, "win": "HE STOOD ALONE",
			"lead": [
				["sanjaya", "One by one he drove them back: Drona, Kripa, Karna, Ashwatthama, Duryodhana himself. He killed Lakshmana, Duryodhana's son."],
				["karna", "Teacher, I am standing here only because it would be a shame to run. How do we stop this boy?"],
				["dronacharya", "While he holds a bow, you cannot. Break the bow. Kill the horses. Then all of you, together."],
			],
			"cues": [[0.7, "SIX GREAT WARRIORS CLOSE IN", "nagastra"]],
		}],
		"after": [
			["sanjaya", "They cut his bow from behind. They killed his horses and his driver. He fought with a sword, and they broke it. He took up a chariot wheel and ran at Drona, and they broke that too."],
			["sanjaya", "He was struck down as he rose from the ground. Six great warriors killed one boy, and then they cheered. The birds cried out that it was not right."],
			["arjuna", "Why does no one meet my eyes? Where is my son? He always comes out to greet me."],
			["arjuna", "Hear me. Tomorrow, before the sun sets, I will kill Jayadratha. If I do not, I will walk into the fire."],
			["sanjaya", "That night, in a dream, Krishna led him to the mountain of Shiva, and the god gave him the Pashupata."],
		],
	},
	{
		"title": "Before the Sun Sets", "book": "Drona Parva", "verse": "14.17", "gift": "vasavishakti",
		"about": "The whole Kaurava army stands between Arjuna and Jayadratha. He has until sunset.",
		"before": [
			["krishna", "Miles of men, Arjuna. Drona at the gate, and Jayadratha behind them all, with Karna, Kripa and Ashwatthama around him."],
			["dronacharya", "You will not reach Jayadratha without defeating me first."],
			["arjuna", "You are my teacher, not my enemy. Give me your blessing, and let me pass."],
			["@", "14.17"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "dronacharya", "goal": "Get past Drona. The sun will not wait", "rule": "sunset", "time": 120.0, "skill": 0.42, "hp": 0.6, "light": "noon",
			"cues": [[0.4, "KRISHNA: \"GO ROUND HIM! WE HAVE NO TIME!\"", ""]],
		}, {
			"hero": "arjuna", "foe": "karna", "goal": "Beat Karna before the sun sets", "rule": "sunset", "time": 170.0, "skill": 0.52, "hp": 0.95, "light": "dusk",
			"lead": [
				["sanjaya", "At noon the horses could go no further. Arjuna struck the earth with an arrow and a lake sprang up, and Krishna washed and watered the horses in the middle of the battle, smiling."],
				["sanjaya", "Now the sun hung low. Between Arjuna and Jayadratha stood Karna."],
			],
			"foe_astras": ["suryastra", "agneyastra", "nagastra", "bhargavastra", "vajrastra"],
			"cues": [[0.6, "THE SUN IS SINKING", "suryastra"], [0.25, "THE SKY GROWS DARK", ""]],
		}],
		"after": [
			["sanjaya", "Darkness fell over the sun. Our men threw down their weapons and cheered, and Jayadratha lifted his head to look."],
			["krishna", "It has not set, Arjuna. It is only hidden. There is the sun. And there is Jayadratha."],
			["sanjaya", "One arrow took his head from his shoulders, and carried it far away to the lap of his father at prayer."],
			["sanjaya", "That night no one stopped fighting. By torchlight Ghatotkacha came down on us like a storm, and Karna, with no other way left, threw the spear of Indra that he had been keeping for Arjuna. It can be used only once."],
			["krishna", "Weep for Ghatotkacha, all of you. But Karna no longer has the spear. Tonight, for the first time, I will sleep."],
		],
	},
	{
		"title": "The Death of the Teacher", "book": "Drona Parva", "verse": "15.5", "gift": "narayanastra",
		"about": "Drona is burning whole armies with divine weapons. While he fights, nothing can stop him. Only one piece of news could make him lay down his bow.",
		"before": [
			["krishna", "He cannot be beaten while he holds a weapon. He would put it down only if he heard that his son was dead."],
			["bhima", "I have just killed an elephant. Its name was Ashwatthama."],
			["arjuna", "No. I will have no part in this lie."],
			["dronacharya", "Then stand and fight me, best of my pupils. One last lesson."],
			["@", "15.5"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "dronacharya", "goal": "Hold Drona, your teacher, one last time", "rule": "", "skill": 0.58, "hp": 1.2, "light": "morning",
			"cues": [[0.7, "DRONA LOOSES THE WEAPON OF BRAHMA", "brahmastra"], [0.35, "\"I TAUGHT YOU WELL\"", "vajrastra"]],
		}, {
			"hero": "arjuna", "foe": "ashwatthama", "goal": "Withstand Ashwatthama's rage", "rule": "", "skill": 0.55, "hp": 0.9, "light": "storm",
			"foe_astras": ["narayanastra", "agneyastra", "suryastra", "nagastra", "vajrastra"],
			"lead": [
				["dronacharya", "Yudhishthira, you have never told a lie. Is my son dead?"],
				["yudhishthira", "Ashwatthama is dead..."],
				["sanjaya", "\"...the elephant,\" he said, too softly to be heard. His chariot had always floated a hand above the earth. In that moment it came down."],
				["sanjaya", "Drona laid down his bow, sat down in his chariot, and closed his eyes. Dhrishtadyumna cut off his head, while Arjuna cried out to him to stop."],
				["ashwatthama", "They killed my father while he sat unarmed. I have a weapon that he gave me, the weapon of Narayana. Let them all burn."],
			],
			"cues": [[0.85, "THE WEAPON OF NARAYANA", "narayanastra"], [0.4, "\"FOR MY FATHER!\"", "agneyastra"]],
		}],
		"after": [
			["krishna", "Put down your weapons! All of you, get down from your chariots! It strikes only those who fight it!"],
			["sanjaya", "They obeyed. Only Bhima would not, and the fire closed round him, until Krishna and Arjuna pulled him down by force. Then the weapon passed over them, and was gone."],
			["duryodhana", "Use it again, Ashwatthama!"],
			["ashwatthama", "It cannot be used twice. It would turn on us."],
		],
	},
	{
		"title": "Karna Commands", "book": "Karna Parva", "verse": "16.21", "gift": "",
		"about": "Karna leads the army at last. Ashwatthama, still burning for his father, comes looking for Arjuna.",
		"before": [
			["duryodhana", "Bhishma and Drona loved the Pandavas, and held back. You never will. The army is yours, my friend."],
			["karna", "I have waited for this all my life."],
			["ashwatthama", "First he is mine. Arjuna, you stood there while they killed my father."],
			["arjuna", "I did. I will carry it always."],
			["@", "16.21"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "ashwatthama", "goal": "Defeat Ashwatthama", "rule": "", "skill": 0.62, "hp": 1.15, "light": "noon",
			"foe_astras": ["agneyastra", "nagastra", "suryastra", "bhargavastra", "vajrastra"],
			"cues": [[0.7, "ARROWS COME FROM EVERY SIDE", "bhargavastra"], [0.3, "ASHWATTHAMA WILL NOT YIELD", "agneyastra"]],
		}],
		"after": [
			["sanjaya", "His horses bolted with him, O King, or one of them would have died there."],
			["sanjaya", "On the other side Karna caught Nakula with the end of his bow round his neck, and let him go. He had promised Kunti, his mother and theirs, to spare all of her sons but Arjuna."],
			["karna", "Tomorrow, Duryodhana. Give me Shalya to drive my horses, and tomorrow there will be only one of us."],
		],
	},
	{
		"title": "Karna and Arjuna", "book": "Karna Parva", "verse": "17.20", "gift": "brahmashirsha",
		"about": "Two brothers who do not know that they are brothers, or only one of them does. The gods gather in the sky to watch.",
		"before": [
			["sanjaya", "That morning Bhima met Dushasana, who had dragged Draupadi by her hair, and kept the terrible vow that he had made that day."],
			["karna", "If I die today, Shalya, what will you do?"],
			["krishna", "The sun may fall from the sky, Arjuna, before Karna kills you. But be careful. I have never seen his equal."],
			["arjuna", "Today one of us will end the grief of the other's enemies."],
			["@", "17.20"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "karna", "goal": "Defeat Karna", "rule": "", "falls": true, "skill": 0.7, "hp": 1.35, "light": "dusk",
			"foe_astras": ["nagastra", "bhargavastra", "suryastra", "agneyastra", "vajrastra"],
			"cues": [[0.8, "THE SERPENT ARROW! KRISHNA PRESSES THE CHARIOT DOWN", "nagastra"], [0.5, "KARNA CALLS THE WEAPON OF PARASHURAMA", "bhargavastra"], [0.22, "THE EARTH SWALLOWS KARNA'S WHEEL", "slow"]],
		}],
		"after": [
			["karna", "Wait, Arjuna! My wheel is stuck fast. Remember the laws of war, and let me lift it."],
			["krishna", "Where was the law, Karna, when Draupadi was dragged into the hall? Where was it when six of you killed Abhimanyu?"],
			["sanjaya", "Karna hung his head. He reached for the weapon of Brahma, and the words would not come to him, as his teacher had foretold. Then Arjuna's arrow flew."],
			["sanjaya", "A light rose from his body, and went into the sun."],
		],
	},
	{
		"title": "The Lake and the Mace", "book": "Shalya Parva", "verse": "18.78", "gift": "",
		"about": "Shalya falls to Yudhishthira, and Shakuni to Sahadeva. Of eleven armies four men are left. Duryodhana hides beneath a lake, and Bhima has come for him.",
		"before": [
			["sanjaya", "By a spell your son turned the water solid, O King, and lay down to rest at the bottom of the lake. Hunters told the Pandavas."],
			["yudhishthira", "Come out, Duryodhana! Choose any one of us, and any weapon. If you win, the kingdom is yours."],
			["duryodhana", "I will fight you all, one after another. But I choose the mace."],
			["krishna", "What have you promised him, Yudhishthira? He has struck an iron statue of Bhima with that mace for thirteen years!"],
			["bhima", "Let him come. Remember the hall, Duryodhana. Remember where you told Draupadi to sit."],
			["@", "18.78"],
		],
		"battles": [{
			"hero": "bhima", "foe": "duryodhana", "goal": "Keep Bhima's vow: strike the thighs, and end the war", "rule": "", "falls": true, "skill": 0.66, "hp": 1.25, "light": "dusk",
			"cues": [[0.6, "BALARAMA WATCHES HIS TWO PUPILS", ""], [0.3, "KRISHNA SLAPS HIS THIGH. BHIMA SEES IT", ""]],
		}],
		"after": [
			["duryodhana", "You broke the law of the mace, Bhima. I ruled the earth. I die in battle, like a king. You will live on, in an empty world."],
			["sanjaya", "Flowers fell on him from the sky, and the Pandavas hung their heads."],
			["krishna", "Bhishma, Drona, Karna, Duryodhana: none of them could have been beaten in a fair fight. I carry that, for your sake. It is evening. Let us rest."],
			["sanjaya", "So ended the eighteenth day. But not the war. Three men on our side were still alive."],
		],
	},
	{
		"title": "The Last Astra", "book": "Sauptika Parva", "verse": "2.63", "gift": "", "epilogue": true,
		"about": "In the night, Ashwatthama murders the sleeping camp. Arjuna and Krishna find him by the Ganga, with nothing in his hand but a blade of grass.",
		"before": [
			["sanjaya", "He sat awake under a tree, O King, and saw an owl kill the sleeping crows. Then he knew what he would do."],
			["sanjaya", "He went into the camp in the dark. He killed Dhrishtadyumna, and Shikhandi, and the five young sons of Draupadi in their beds. I lost my sight that morning, when your son died."],
			["ashwatthama", "I have no bow. I have a blade of grass, and the word my father taught me. Let there be no Pandavas."],
			["krishna", "The Brahmashirsha! Arjuna, the weapon Drona gave you! Now!"],
			["@", "2.63"],
		],
		"battles": [{
			"hero": "arjuna", "foe": "ashwatthama", "goal": "End it. Stop Ashwatthama", "rule": "", "skill": 0.72, "hp": 1.3, "light": "night",
			"foe_astras": ["brahmashirsha", "agneyastra", "nagastra", "bhargavastra", "suryastra"],
			"cues": [[0.85, "\"LET THERE BE NO PANDAVAS!\"", "brahmashirsha"], [0.4, "THE SAGES STAND BETWEEN THE FIRES", "agneyastra"]],
		}],
		"after": [
			["vyasa", "Two such weapons will burn the world. Call them back, both of you!"],
			["sanjaya", "Arjuna called his back. Ashwatthama did not know how. He turned it on the unborn children of the Pandavas."],
			["krishna", "The child will die, and I will give him life again. But you, Ashwatthama, will walk the earth for three thousand years, alone, and no one will speak to you."],
			["sanjaya", "They took the jewel from his forehead, and let him go."],
			["yudhishthira", "We have won, Krishna. Look at it. This victory feels like defeat."],
			["sanjaya", "He was crowned in Hastinapura. Bhishma, on his bed of arrows, taught him how a king should live, and when the sun turned north he closed his eyes. The child was born, and they named him Parikshit."],
			["sanjaya", "Where there is dharma, there is victory. This is the story of the great war."],
		],
	},
]


const VERSE_VOICES := {
	"1.1": "dhritarashtra", "1.47": "", "11.12": "sanjaya", "18.78": "sanjaya",
	"1.32": "arjuna", "2.4": "arjuna", "2.7": "arjuna", "3.1": "arjuna", "6.34": "arjuna", "11.3": "arjuna", "11.16": "arjuna", "11.19": "arjuna", "11.28": "arjuna",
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
