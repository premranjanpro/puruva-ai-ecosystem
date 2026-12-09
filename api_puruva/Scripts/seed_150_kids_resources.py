"""
Seed 50 Kids Quizzes, 50 Kids Puzzles (20 4-Slide Order + 20 Photo Slice Jigsaw + 10 Visual Riddles),
and 50 Kids Stories with verified HD images into PostgreSQL `kids_learning_resource`.
Idempotent: safe to re-run anytime (ON CONFLICT DO UPDATE).
"""
import json
import subprocess

IMG = {
    "lion": "https://images.unsplash.com/photo-1546182990-dffeafbe841d?w=600",
    "elephant": "https://images.unsplash.com/photo-1557050543-4d5f4e07ef46?w=600",
    "tiger": "https://images.unsplash.com/photo-1561731216-c3a4d99437d5?w=600",
    "rabbit": "https://images.unsplash.com/photo-1585110396000-c9ffd4e4b308?w=600",
    "monkey": "https://images.unsplash.com/photo-1540573133985-87b6da6d54a9?w=600",
    "dog": "https://images.unsplash.com/photo-1543466835-00a7907e9de1?w=600",
    "cat": "https://images.unsplash.com/photo-1514888286974-6c03e2ca1dba?w=600",
    "cow": "https://images.unsplash.com/photo-1546445317-29f4545e9d53?w=600",
    "peacock": "https://images.unsplash.com/photo-1536514498073-50e69d39c6cf?w=600",
    "turtle": "https://images.unsplash.com/photo-1437622368342-7a3d73a34c8f?w=600",
    "fish": "https://images.unsplash.com/photo-1522069169874-c58ec4b76be5?w=600",
    "butterfly": "https://thumb.wikimedia.org/wikipedia/commons/thumb/7/73/Monarch_Butterfly_Danaus_plexippus_Male_2664px.jpg/960px-Monarch_Butterfly_Danaus_plexippus_Male_2664px.jpg",
    "crow": "https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c9/Corvus_splendens.jpg/960px-Corvus_splendens.jpg",
    "pigeon": "https://thumb.wikimedia.org/wikipedia/commons/thumb/1/10/Columba_livia_%28Rock_Dove%2C_wild%29%2C_Duncansby_Head%2C_Caithness%2C_Scotland_1.jpg/960px-Columba_livia_%28Rock_Dove%2C_wild%29%2C_Duncansby_Head%2C_Caithness%2C_Scotland_1.jpg",
    "ant": "https://thumb.wikimedia.org/wikipedia/commons/thumb/d/db/Red_Ant_-_March_2025.jpg/960px-Red_Ant_-_March_2025.jpg",
    "apple": "https://images.unsplash.com/photo-1560806887-1e4cd0b6cbd6?w=600",
    "mango": "https://images.unsplash.com/photo-1553279768-865429fa0078?w=600",
    "coconut": "https://thumb.wikimedia.org/wikipedia/commons/thumb/3/32/Cocos_nucifera_-_K%C3%B6hler%E2%80%93s_Medizinal-Pflanzen-187.jpg/960px-Cocos_nucifera_-_K%C3%B6hler%E2%80%93s_Medizinal-Pflanzen-187.jpg",
    "lotus": "https://thumb.wikimedia.org/wikipedia/commons/thumb/e/ed/Sacred_lotus_Nelumbo_nucifera.jpg/960px-Sacred_lotus_Nelumbo_nucifera.jpg",
    "plant": "https://images.unsplash.com/photo-1485955900006-10f4d324d411?w=600",
    "leaf": "https://images.unsplash.com/photo-1518531933037-91b2f5f229cc?w=600",
    "forest": "https://images.unsplash.com/photo-1448375240586-882707db888b?w=600",
    "sun": "https://thumb.wikimedia.org/wikipedia/commons/thumb/8/83/The_Sun_in_white_light.jpg/960px-The_Sun_in_white_light.jpg",
    "moon": "https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e1/FullMoon2010.jpg/960px-FullMoon2010.jpg",
    "stars": "https://images.unsplash.com/photo-1506703719100-a0f3a48c0f86?w=600",
    "clouds": "https://images.unsplash.com/photo-1534088568595-a066f410bcda?w=600",
    "rainbow": "https://thumb.wikimedia.org/wikipedia/commons/thumb/5/5c/Double-alaskan-rainbow.jpg/960px-Double-alaskan-rainbow.jpg",
    "sunset": "https://thumb.wikimedia.org/wikipedia/commons/thumb/f/f6/Full_cycle_of_a_Sunset_on_the_high_plains_of_the_Mojave_Desert.jpg/960px-Full_cycle_of_a_Sunset_on_the_high_plains_of_the_Mojave_Desert.jpg",
    "ocean": "https://images.unsplash.com/photo-1524704654690-b56c05c78a00?w=600",
    "dino": "https://thumb.wikimedia.org/wikipedia/commons/thumb/9/94/Tyrannosaurus_Rex_Holotype.jpg/960px-Tyrannosaurus_Rex_Holotype.jpg",
    "plane": "https://images.unsplash.com/photo-1436491865332-7a61a109cc05?w=600",
    "ball": "https://images.unsplash.com/photo-1575361204480-aadea25e6e68?w=600",
    "house": "https://images.unsplash.com/photo-1518780664697-55e3ad937233?w=600",
    "brush": "https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c3/Toothbrush_20050716_004.jpg/960px-Toothbrush_20050716_004.jpg",
    "taj": "https://images.unsplash.com/photo-1564507592333-c60657eea523?w=600",
    "redfort": "https://images.unsplash.com/photo-1587474260584-136574528ed5?w=600",
    "qutub": "https://images.unsplash.com/photo-1548013146-72479768bada?w=600",
    "palace": "https://images.unsplash.com/photo-1590073242678-70ee3fc28e8e?w=600",
    "space": "https://images.unsplash.com/photo-1518709268805-4e9042af9f23?w=600",
}

def sql_str(v: str) -> str:
    return "'" + v.replace("'", "''") + "'"

def build_quizzes():
    # 50 curated quizzes: 25 visual 4-option distinct-image quizzes + 25 math/science/hindi/gk quizzes
    visual_specs = [
        ("q_01", "Animals", "LKG", "age_3_5", 3, 6, "Easy", "Jungle ka Raja (Lion) chuno!", "In chaaro photos mein se Jungle ka Raja Sher kaun hai?", [("Sher (Lion)", "lion"), ("Haathi (Elephant)", "elephant"), ("Baagh (Tiger)", "tiger"), ("Khargosh (Rabbit)", "rabbit")], 0, "Iski gardan par sunehre baal hote hain!", "Shabash! Sher jungle ka raja hai!"),
        ("q_02", "Animals", "LKG", "age_3_5", 3, 6, "Easy", "Lambi Soond wala Janwar!", "Kis janwar ki lambi soond aur bade kaan hote hain?", [("Billi (Cat)", "cat"), ("Haathi (Elephant)", "elephant"), ("Kutta (Dog)", "dog"), ("Bandar (Monkey)", "monkey")], 1, "Ye apni soond se paani peeta hai!", "Bilkul sahi! Haathi ki lambi soond hoti hai!"),
        ("q_03", "Animals", "Class 1", "age_5_8", 5, 8, "Easy", "Bharat ka Rashtriya Pashu!", "Hamara National Animal (Rashtriya Pashu) kaun sa hai?", [("Sher (Lion)", "lion"), ("Gaaye (Cow)", "cow"), ("Baagh (Tiger)", "tiger"), ("Kachhua (Turtle)", "turtle")], 2, "Iske shareer par kaali dhaariyan (stripes) hoti hain!", "Wah! Royal Bengal Tiger hamara National Animal hai!"),
        ("q_04", "Animals", "LKG", "age_3_5", 3, 6, "Easy", "Gajar khane wala Dost!", "Laal gajar aur lambe kaan wala pyara janwar kaun hai?", [("Kutta (Dog)", "dog"), ("Bandar (Monkey)", "monkey"), ("Machhli (Fish)", "fish"), ("Khargosh (Rabbit)", "rabbit")], 3, "Ye hop-hop karke tez bhaagta hai!", "Shabash! Khargosh ko gajar bahut pasand hai!"),
        ("q_05", "Animals", "LKG", "age_3_5", 3, 6, "Easy", "Meow-Meow kaun bolti hai?", "Doodh peene aur Meow-Meow bolne wali kaun hai?", [("Billi (Cat)", "cat"), ("Gaaye (Cow)", "cow"), ("Mor (Peacock)", "peacock"), ("Kauwa (Crow)", "crow")], 0, "Ye chuhe pakadti hai!", "Sahi jawab! Billi Meow-Meow karti hai!"),
        ("q_06", "Animals", "LKG", "age_3_5", 3, 6, "Easy", "Wafadaar Dost (Wuff-Wuff)!", "Ghar ki rakhwali karne wala aur pooch hilane wala janwar?", [("Billi (Cat)", "cat"), ("Kutta (Dog)", "dog"), ("Khargosh (Rabbit)", "rabbit"), ("Bandar (Monkey)", "monkey")], 1, "Ye Wuff-Wuff bhaunkta hai!", "Superstar! Kutta sabse wafadaar dost hota hai!"),
        ("q_07", "Animals", "Class 1", "age_5_8", 5, 8, "Easy", "Meetha Doodh kaun deti hai?", "Humein taaza aur paushtik doodh dene wala janwar kaun hai?", [("Sher (Lion)", "lion"), ("Baagh (Tiger)", "tiger"), ("Gaaye (Cow)", "cow"), ("Kachhua (Turtle)", "turtle")], 2, "Ye Moo-Moo bolti hai aur ghaas khati hai!", "Bahut badhiya! Gaaye humein doodh deti hai!"),
        ("q_08", "Animals", "Class 1", "age_5_8", 5, 8, "Easy", "Kela khane aur Ped par koodne wala!", "Ek ped se doosre ped par kaun koodta hai?", [("Haathi (Elephant)", "elephant"), ("Kachhua (Turtle)", "turtle"), ("Machhli (Fish)", "fish"), ("Bandar (Monkey)", "monkey")], 3, "Iski lambi poonch hoti hai aur kela pasand hai!", "Shabash! Bandar pedon par chhalang lagata hai!"),
        ("q_09", "GK", "Class 1", "age_5_8", 5, 8, "Easy", "Bharat ka Rashtriya Pakshi!", "Baarish mein sundar pankh faila kar kaun naachta hai?", [("Mor (Peacock)", "peacock"), ("Kauwa (Crow)", "crow"), ("Kabootar (Pigeon)", "pigeon"), ("Titli (Butterfly)", "butterfly")], 0, "Iske neele-hare chamkile pankh hote hain!", "Wah! Mor (Peacock) hamara National Bird hai!"),
        ("q_10", "Nature", "LKG", "age_3_5", 3, 6, "Easy", "Paani ki Rani kaun hai?", "Machhli jal ki rani hai — inmein se machhli pehchano!", [("Kachhua (Turtle)", "turtle"), ("Machhli (Fish)", "fish"), ("Titli (Butterfly)", "butterfly"), ("Chinti (Ant)", "ant")], 1, "Ye paani ke andar tairti hai!", "Bilkul sahi! Machhli paani mein rehti hai!"),
        ("q_11", "Nature", "LKG", "age_3_5", 3, 6, "Easy", "Phoolon par mandrane wali!", "Rang-birange pankhon ke saath phoolon par kaun udti hai?", [("Kauwa (Crow)", "crow"), ("Chinti (Ant)", "ant"), ("Titli (Butterfly)", "butterfly"), ("Kabootar (Pigeon)", "pigeon")], 2, "Ye phoolon ka ras peeti hai!", "Shabash! Titli phoolon par udti hai!"),
        ("q_12", "Nature", "Class 1", "age_5_8", 5, 8, "Easy", "Phalon ka Raja kaun hai?", "Peela meetha phal jise Phalon ka Raja kehte hain?", [("Seb (Apple)", "apple"), ("Nariyal (Coconut)", "coconut"), ("Kamal (Lotus)", "lotus"), ("Aam (Mango)", "mango")], 3, "Ye garmiyon mein aata hai aur Bharat ka National Fruit hai!", "Yummy! Aam (Mango) Phalon ka Raja hai!"),
        ("q_13", "Alphabet", "Nursery", "age_3_5", 3, 5, "Easy", "A for ... pehchano!", "English Alphabet mein A for kaun sa laal phal hota hai?", [("Apple (Seb)", "apple"), ("Ball (Gend)", "ball"), ("Cat (Billi)", "cat"), ("Dog (Kutta)", "dog")], 0, "An apple a day keeps the doctor away!", "Shabash! A for Apple!"),
        ("q_14", "Alphabet", "Nursery", "age_3_5", 3, 5, "Easy", "B for ... pehchano!", "B for khelne wali gol cheez kaun si hai?", [("Apple", "apple"), ("Ball", "ball"), ("House", "house"), ("Plant", "plant")], 1, "Isse football aur cricket khelte hain!", "Super! B for Ball!"),
        ("q_15", "GK", "Class 1", "age_5_8", 5, 8, "Easy", "Bharat ka Rashtriya Phool!", "Paani mein khilne wala hamara National Flower kaun hai?", [("Patta (Leaf)", "leaf"), ("Paudha (Plant)", "plant"), ("Kamal (Lotus)", "lotus"), ("Nariyal (Coconut)", "coconut")], 2, "Ye gulabi rang ka hota hai!", "Wah! Kamal (Lotus) hamara National Flower hai!"),
        ("q_16", "Space", "Class 1", "age_5_8", 5, 8, "Easy", "Din mein roshni kaun deta hai?", "Subah aasman mein chamakne wala garm taara kaun hai?", [("Chanda (Moon)", "moon"), ("Baadal (Clouds)", "clouds"), ("Indradhanush", "rainbow"), ("Sooraj (Sun)", "sun")], 3, "Isse humein dhoop aur garmi milti hai!", "Sahi jawab! Sooraj humein din mein roshni deta hai!"),
        ("q_17", "Space", "LKG", "age_3_5", 3, 6, "Easy", "Raat ke Chanda Mama!", "Raat ko aasman mein gol chamakne wale Chanda Mama kaun hain?", [("Chanda (Moon)", "moon"), ("Sooraj (Sun)", "sun"), ("Indradhanush", "rainbow"), ("Samundar (Ocean)", "ocean")], 0, "Chanda Mama door ke!", "Shabash! Raat ko Chanda Mama chamakte hain!"),
        ("q_18", "Nature", "Class 1", "age_5_8", 5, 8, "Easy", "7 Rangon ka Jadoo!", "Baarish ke baad aasman mein 7 rangon wala kya dikhta hai?", [("Baadal (Clouds)", "clouds"), ("Indradhanush (Rainbow)", "rainbow"), ("Taare (Stars)", "stars"), ("Jungle (Forest)", "forest")], 1, "Isme VIBGYOR ke 7 rang hote hain!", "Wah! Indradhanush (Rainbow) mein 7 rang hote hain!"),
        ("q_19", "GK", "Class 2", "age_5_8", 6, 9, "Medium", "Agra ka Safed Ajooba!", "Safed sangmarmar (white marble) se bana Taj Mahal pehchano!", [("Lal Qila", "redfort"), ("Qutub Minar", "qutub"), ("Taj Mahal", "taj"), ("Hawa Mahal", "palace")], 2, "Ye duniya ke 7 ajoobon mein se ek hai!", "Shabash Explorer! Yeh Agra ka Taj Mahal hai!"),
        ("q_20", "GK", "Class 2", "age_5_8", 6, 9, "Medium", "Delhi ka Lal Qila!", "15 August ko Tiranga jahan lehraya jata hai — Lal Qila chuno!", [("Taj Mahal", "taj"), ("Qutub Minar", "qutub"), ("Ghar (House)", "house"), ("Lal Qila (Red Fort)", "redfort")], 3, "Ye laal patthar se bana hai!", "Bahut badhiya! Delhi ka Lal Qila!"),
        ("q_21", "GK", "Class 2", "age_5_8", 6, 9, "Medium", "Oonchi Minar pehchano!", "Delhi ki sabse oonchi itihaasik minar kaun si hai?", [("Qutub Minar", "qutub"), ("Taj Mahal", "taj"), ("Lal Qila", "redfort"), ("Palace", "palace")], 0, "Ye 73 meter oonchi hai!", "Sahi jawab! Qutub Minar!"),
        ("q_22", "Science", "Class 2", "age_5_8", 5, 9, "Easy", "Aasman mein udne wala!", "Yatriyon ko ek shehar se doosre shehar aasman mein kaun le jata hai?", [("Ghar (House)", "house"), ("Hawai Jahaz (Airplane)", "plane"), ("Gend (Ball)", "ball"), ("Kachhua (Turtle)", "turtle")], 1, "Iske do bade pankh (wings) hote hain!", "Super! Hawai Jahaz (Airplane) aasman mein udta hai!"),
        ("q_23", "Science", "Class 1", "age_5_8", 4, 8, "Easy", "Daant saaf karne ka dost!", "Subah-shaam daant chamkane ke liye hum kya use karte hain?", [("Seb (Apple)", "apple"), ("Gend (Ball)", "ball"), ("Toothbrush", "brush"), ("Patta (Leaf)", "leaf")], 2, "Is par toothpaste lagate hain!", "Good Habit Champ! Roz 2 baar brush karna chahiye!"),
        ("q_24", "Animals", "Class 2", "age_5_8", 5, 9, "Medium", "Karodon saal pehle ka Vishal Jeev!", "Kaun sa vishal prachin jeev ab Dharti par nahi rehta?", [("Haathi (Elephant)", "elephant"), ("Sher (Lion)", "lion"), ("Kachhua (Turtle)", "turtle"), ("Dinosaur", "dino")], 3, "T-Rex inka sabse famous naam hai!", "Wah! Dinosaurs karodon saal pehle rehte the!"),
        ("q_25", "Animals", "Class 1", "age_5_8", 4, 8, "Easy", "Dheere chalne wala par Race jeetne wala!", "Apne peeth par mazboot shell lekar dheere kaun chalta hai?", [("Kachhua (Turtle)", "turtle"), ("Khargosh (Rabbit)", "rabbit"), ("Chinti (Ant)", "ant"), ("Machhli (Fish)", "fish")], 0, "Slow and steady wins the race!", "Shabash! Kachhua (Turtle) lagatar chal kar jeet jata hai!"),
    ]

    text_specs = [
        ("q_26", "Math", "UKG", "age_3_5", 4, 6, "Easy", "Seb ki Ginti (2 + 3)", "Agar 2 laal seb mein 3 aur seb milayein, toh kitne seb honge?", ["5", "4", "6", "3"], 0, "2 ke baad 3 ungli gino: 3, 4, 5!", "2 + 3 = 5 seb! Shabash!", "apple", "🍎"),
        ("q_27", "Math", "Class 1", "age_5_8", 5, 8, "Easy", "Aam ki Ginti (5 + 4)", "Puruva ke paas 5 aam hain aur 4 aur mile, kul kitne aam?", ["8", "9", "10", "7"], 1, "5 ke baad 4 gino!", "5 + 4 = 9 meethhe aam!", "mango", "🥭"),
        ("q_28", "Math", "Class 1", "age_5_8", 5, 8, "Easy", "Ghatana Seekho (10 - 3)", "10 taaron mein se 3 baadal mein chhup gaye, kitne bache?", ["6", "8", "7", "5"], 2, "10 se 3 peeche gino: 9, 8, 7!", "10 - 3 = 7 taare!", "stars", "⭐"),
        ("q_29", "Math", "Class 2", "age_5_8", 6, 9, "Medium", "2 ka Pahada (2 × 6)", "2 × 6 (2 chhakke) kitne hote hain?", ["10", "14", "16", "12"], 3, "6 + 6 jodo!", "2 × 6 = 12! Bahut badhiya!", "ball", "🧮"),
        ("q_30", "Math", "Class 2", "age_5_8", 6, 9, "Medium", "5 ka Pahada (5 × 5)", "5 × 5 kitna hota hai?", ["25", "20", "30", "15"], 0, "5 ko 5 baar jodo!", "5 × 5 = 25! Superstar!", "sun", "🔢"),
        ("q_31", "Math", "Class 3", "age_9_12", 8, 12, "Medium", "3 ka Pahada (3 × 8)", "3 × 8 kitna hota hai?", ["21", "24", "27", "18"], 1, "3 × 7 = 21 mein 3 jodo!", "3 × 8 = 24! Genius!", "space", "🚀"),
        ("q_32", "Math", "Class 3", "age_9_12", 8, 12, "Hard", "1 Ghante mein Minutes", "1 ghante (hour) mein kitne minute hote hain?", ["30", "100", "60", "24"], 2, "Ghadi mein 12 tak 5-5 ke steps gino!", "1 ghante mein 60 minutes hote hain!", "sun", "⏰"),
        ("q_33", "Math", "Class 2", "age_5_8", 6, 9, "Easy", "Saptah ke Din", "Ek hafte (week) mein kitne din hote hain?", ["5", "6", "8", "7"], 3, "Somwar se Raviwar tak gino!", "Ek hafte mein 7 din hote hain!", "rainbow", "📅"),
        ("q_34", "Math", "Class 3", "age_9_12", 8, 12, "Medium", "Saal ke Mahine", "Ek saal (year) mein kitne mahine hote hain?", ["12", "10", "14", "11"], 0, "January se December tak gino!", "Ek saal mein 12 mahine hote hain!", "moon", "🗓️"),
        ("q_35", "Math", "Class 4", "age_9_12", 9, 12, "Hard", "Triangle ke Sides", "Ek Triangle (Tribhuj) mein kitni bhujaayein (sides) hoti hain?", ["4", "3", "5", "6"], 1, "Tri ka matlab 3 hota hai!", "Triangle mein 3 sides hoti hain!", "house", "🔺"),
        ("q_36", "Science", "Class 1", "age_5_8", 5, 8, "Easy", "Paudhe ko kya chahiye?", "Paudhe ko bada hone ke liye sabse zaroori kya hai?", ["Chocolate", "Kagaz", "Dhoop aur Paani", "Plastic"], 2, "Sooraj aur baarish yaad karo!", "Paudhe dhoop, paani aur hawa se khana banate hain!", "plant", "🌱"),
        ("q_37", "Science", "Class 2", "age_5_8", 6, 9, "Easy", "Patte Hare kyun hote hain?", "Pedon ke patte hare rang ke kis pigment ki wajah se hote hain?", ["Paani", "Mitti", "Hawa", "Chlorophyll"], 3, "Iska naam C se shuru hota hai!", "Chlorophyll patton ko hara rang deta hai!", "leaf", "🍃"),
        ("q_38", "Science", "Class 2", "age_5_8", 6, 9, "Medium", "Solar System ka Red Planet", "Kis grah (planet) ko Red Planet (Laal Grah) kaha jata hai?", ["Mars (Mangal)", "Earth (Prithvi)", "Venus", "Saturn"], 0, "Iski mitti laal iron oxide se bhari hai!", "Mars ko Red Planet kehte hain!", "space", "🪐"),
        ("q_39", "Science", "Class 3", "age_9_12", 8, 12, "Medium", "Sabse Bada Planet", "Hamare Solar System ka sabse bada planet kaun sa hai?", ["Earth", "Jupiter (Brihaspati)", "Mars", "Mercury"], 1, "Iska naam J se shuru hota hai!", "Jupiter Solar System ka sabse bada planet hai!", "space", "🌌"),
        ("q_40", "Science", "Class 3", "age_9_12", 8, 12, "Medium", "Saans lene ki Gas", "Insaan saans lene ke liye kaun si gas andar lete hain?", ["Nitrogen", "Helium", "Oxygen", "Carbon"], 2, "Ped humein yahi gas dete hain!", "Humein jeene ke liye Oxygen chahiye!", "forest", "🌬️"),
        ("q_41", "Science", "Class 2", "age_5_8", 5, 9, "Easy", "Paani jamne par kya banta hai?", "Jab paani bahut thanda ho jata hai toh kya ban jata hai?", ["Bhaap", "Dhool", "Aag", "Barf (Ice)"], 3, "Freezer mein rakhne par kya banta hai?", "Thanda hone par paani Barf (Ice) ban jata hai!", "ocean", "🧊"),
        ("q_42", "Hindi", "LKG", "age_3_5", 3, 6, "Easy", "क से कौन सा फूल?", "Hindi Varnamala mein 'क' se kaun sa sundar phool hota hai?", ["कमल (Lotus)", "आम (Mango)", "शेर (Lion)", "घर (House)"], 0, "Ye paani mein khilta hai!", "क से कमल! Bahut badhiya!", "lotus", "🪷"),
        ("q_43", "Hindi", "LKG", "age_3_5", 3, 6, "Easy", "ख से प्यारा जानवर", "Hindi Varnamala mein 'ख' se gajar khane wala janwar?", ["हाथी", "खरगोश (Rabbit)", "मोर", "बिल्ली"], 1, "Iske lambe kaan hote hain!", "ख से खरगोश! Shabash!", "rabbit", "🐰"),
        ("q_44", "Hindi", "UKG", "age_3_5", 4, 7, "Easy", "म से पानी की रानी", "'म' से पानी में तैरने वाली कौन होती है?", ["गाय", "तोता", "मछली (Fish)", "कुत्ता"], 2, "मछली जल की रानी है!", "म से मछली! Wah!", "fish", "🐟"),
        ("q_45", "Hindi", "Class 1", "age_5_8", 5, 8, "Easy", "सूरज का विलोम (Opposite)", "'दिन' (Day) ka ulta shabd kya hota hai?", ["सुबह", "शाम", "दोपहर", "रात (Night)"], 3, "Jab chanda mama aate hain!", "दिन का विलोम रात होता है!", "moon", "🌙"),
        ("q_46", "Hindi", "Class 2", "age_5_8", 6, 9, "Medium", "पेड़ का पर्यायवाची", "'पेड़' ko aur kis naam se bulate hain?", ["वृक्ष (Vriksh)", "नदी", "पहाड़", "आकाश"], 0, "व से शुरू होने वाला शब्द!", "पेड़ को वृक्ष या तरु भी कहते हैं!", "forest", "🌳"),
        ("q_47", "GK", "Class 1", "age_5_8", 5, 8, "Easy", "Bharat ki Rajdhani", "Bharat (India) ki capital (rajdhani) kaun si hai?", ["Mumbai", "New Delhi", "Jaipur", "Kolkata"], 1, "Yahan Lal Qila aur India Gate hain!", "New Delhi Bharat ki rajdhani hai!", "redfort", "🇮🇳"),
        ("q_48", "GK", "Class 2", "age_5_8", 6, 9, "Medium", "Tirange mein Rang", "Hamare Tirange (National Flag) mein sabse upar kaun sa rang hai?", ["Hara (Green)", "Safed (White)", "Kesariya (Saffron)", "Neela (Blue)"], 2, "Ye himmat aur tyag ka prateek hai!", "Sabse upar Kesariya, beech mein Safed aur neeche Hara!", "taj", "🇮🇳"),
        ("q_49", "GK", "Class 3", "age_9_12", 8, 12, "Medium", "Sabse Tez Daudne wala Janwar", "Zameen par sabse tez daudne wala janwar kaun hai?", ["Haathi", "Kachhua", "Bhalu", "Cheetah"], 3, "Ye 100 km/hr se bhi tez daud sakta hai!", "Cheetah duniya ka sabse tez zameeni janwar hai!", "tiger", "🐆"),
        ("q_50", "GK", "Class 3", "age_9_12", 8, 12, "Hard", "Prithvi par kitne Mahadeep?", "Dharti (Earth) par kul kitne Continents (Mahadeep) hain?", ["7", "5", "4", "9"], 0, "Asia sabse bada continent hai!", "Prithvi par 7 continents hain!", "ocean", "🌍"),
    ]

    rows = []
    for i, (qid, cat, cls, ag, amin, amax, diff, title, prompt, opts, cidx, hint, exp) in enumerate(visual_specs, 1):
        opt_labels = [o[0] for o in opts]
        opt_imgs = [IMG[o[1]] for o in opts]
        rows.append({
            "id": qid, "resource_type": "question", "category": cat, "class_level": cls,
            "age_group_id": ag, "age_min": amin, "age_max": amax, "language": "hinglish",
            "difficulty": diff, "tags": f"{cat.lower()},visual_quiz", "title": title,
            "prompt_text": prompt, "options_json": json.dumps(opt_labels),
            "option_images_json": json.dumps(opt_imgs), "puzzle_config_json": "{}",
            "accepted_answers_json": json.dumps([opt_labels[cidx].lower()]),
            "correct_index": cidx, "hint_text": hint, "explanation": exp,
            "story_content": "", "moral_text": "", "image_url": opt_imgs[cidx],
            "emoji": "❓", "reward_stars": 3 if diff == "Easy" else 5, "world_tag": "zoo", "sort_order": i
        })
    for i, (qid, cat, cls, ag, amin, amax, diff, title, prompt, opts, cidx, hint, exp, ikey, emo) in enumerate(text_specs, 26):
        rows.append({
            "id": qid, "resource_type": "question", "category": cat, "class_level": cls,
            "age_group_id": ag, "age_min": amin, "age_max": amax, "language": "hinglish",
            "difficulty": diff, "tags": f"{cat.lower()},quiz", "title": title,
            "prompt_text": prompt, "options_json": json.dumps(opts),
            "option_images_json": "[]", "puzzle_config_json": "{}",
            "accepted_answers_json": json.dumps([opts[cidx].lower()]),
            "correct_index": cidx, "hint_text": hint, "explanation": exp,
            "story_content": "", "moral_text": "", "image_url": IMG[ikey],
            "emoji": emo, "reward_stars": 3 if diff == "Easy" else 5, "world_tag": "school", "sort_order": i
        })
    return rows

def build_puzzles():
    rows = []
    # 20 x 4-Slide Sequence Order Puzzles (4 distinct images arranged in 1 -> 2 -> 3 -> 4 order)
    slide_sets = [
        ("puz_01", "Jungle Safari Parade", "In 4 jungle doston ko sahi order (1→4) mein sajao!", [("1. Sher (King)", "lion"), ("2. Haathi (Giant)", "elephant"), ("3. Baagh (Stripes)", "tiger"), ("4. Khargosh (Hop)", "rabbit")], "age_3_5", 3, 7, "Easy", "jungle"),
        ("puz_02", "Subah se Raat ka Safar", "Din se raat tak aasman ke 4 nazare sahi kram mein lagao!", [("1. Subah ka Sooraj", "sun"), ("2. Din ke Baadal", "clouds"), ("3. Shaam ka Sunset", "sunset"), ("4. Raat ke Chanda", "moon")], "age_5_8", 5, 9, "Easy", "space"),
        ("puz_03", "India Monuments Tour", "Bharat ki 4 mashhoor imaratein sahi order mein sajao!", [("1. Taj Mahal", "taj"), ("2. Lal Qila", "redfort"), ("3. Qutub Minar", "qutub"), ("4. Royal Palace", "palace")], "age_5_8", 6, 10, "Medium", "india"),
        ("puz_04", "Pet Friends Lineup", "Chaar pyare paltoo aur gaon ke dost sahi order mein lagao!", [("1. Kutta (Dog)", "dog"), ("2. Billi (Cat)", "cat"), ("3. Gaaye (Cow)", "cow"), ("4. Khargosh (Rabbit)", "rabbit")], "age_3_5", 3, 6, "Easy", "park"),
        ("puz_05", "Nature & Fruit Basket", "Phool aur phalon ke 4 slides ko 1→4 order mein lagao!", [("1. Seb (Apple)", "apple"), ("2. Aam (Mango)", "mango"), ("3. Nariyal (Coconut)", "coconut"), ("4. Kamal (Lotus)", "lotus")], "age_3_5", 3, 7, "Easy", "park"),
        ("puz_06", "Birds & Wings Parade", "Uadne wale 4 sundar pakshi aur titli sahi order mein sajao!", [("1. Mor (Peacock)", "peacock"), ("2. Titli (Butterfly)", "butterfly"), ("3. Kabootar (Pigeon)", "pigeon"), ("4. Kauwa (Crow)", "crow")], "age_5_8", 4, 8, "Easy", "zoo"),
        ("puz_07", "Water to Forest World", "Paani se jungle tak 4 prakriti ke slides sajao!", [("1. Samundar", "ocean"), ("2. Machhli", "fish"), ("3. Kachhua", "turtle"), ("4. Hara Jungle", "forest")], "age_5_8", 5, 9, "Easy", "water_park"),
        ("puz_08", "Seed to Green Forest", "Chhote patte se bade jungle tak sahi kram banao!", [("1. Hara Patta", "leaf"), ("2. Chhota Paudha", "plant"), ("3. Kamal ka Phool", "lotus"), ("4. Ghana Jungle", "forest")], "age_5_8", 5, 9, "Medium", "jungle"),
        ("puz_09", "Space Explorer Mission", "Dharti se antariksh tak 4 slides sahi order mein lagao!", [("1. Hawai Jahaz", "plane"), ("2. Neela Aasman", "clouds"), ("3. Chanda Mama", "moon"), ("4. Chamakte Taare", "stars")], "age_5_8", 5, 10, "Medium", "space"),
        ("puz_10", "Good Morning Routine", "Subah uthne ke baad 4 achhi cheezein order mein lagao!", [("1. Sooraj Uga", "sun"), ("2. Daant Brush", "brush"), ("3. Seb Khao", "apple"), ("4. Ball Khelo", "ball")], "age_3_5", 3, 6, "Easy", "school"),
        ("puz_11", "Wild Big Cats & Giants", "4 shaktishali janwaron ko sahi sequence mein lagao!", [("1. Sher (Lion)", "lion"), ("2. Baagh (Tiger)", "tiger"), ("3. Haathi (Elephant)", "elephant"), ("4. Dinosaur", "dino")], "age_5_8", 5, 9, "Medium", "museum"),
        ("puz_12", "Rainbow Weather Story", "Baarish aur dhoop ke 4 slides sahi order mein sajao!", [("1. Sooraj", "sun"), ("2. Baadal", "clouds"), ("3. Indradhanush", "rainbow"), ("4. Sunset", "sunset")], "age_3_5", 4, 8, "Easy", "hill_station"),
        ("puz_13", "Tiny to Giant Animals", "Sabse chhote se sabse bade jeev tak order mein lagao!", [("1. Chinti (Ant)", "ant"), ("2. Titli (Butterfly)", "butterfly"), ("3. Khargosh (Rabbit)", "rabbit"), ("4. Haathi (Elephant)", "elephant")], "age_5_8", 5, 9, "Medium", "zoo"),
        ("puz_14", "A to D Phonics Slides", "ABCD ke 4 picture slides sahi order mein lagao!", [("1. A - Apple", "apple"), ("2. B - Ball", "ball"), ("3. C - Cat", "cat"), ("4. D - Dog", "dog")], "age_3_5", 3, 6, "Easy", "school"),
        ("puz_15", "Jungle Rescue Adventure", "Baby elephant rescue ke 4 adventure slides sajao!", [("1. Jungle Entry", "forest"), ("2. Bandar Dost", "monkey"), ("3. Sher ka Rasta", "lion"), ("4. Haathi Mil Gaya", "elephant")], "age_5_8", 5, 9, "Medium", "jungle"),
        ("puz_16", "Night Sky Wonders", "Shaam se gehri raat ke 4 space slides order mein lagao!", [("1. Sunset", "sunset"), ("2. Chanda", "moon"), ("3. Taare", "stars"), ("4. Deep Space", "space")], "age_9_12", 8, 12, "Hard", "space"),
        ("puz_17", "Animal Homes & Friends", "Ghar se jungle tak 4 slides sahi order mein sajao!", [("1. Pyara Ghar", "house"), ("2. Kutta Dost", "dog"), ("3. Bandar", "monkey"), ("4. Jungle Raja", "lion")], "age_3_5", 4, 7, "Easy", "city"),
        ("puz_18", "Healthy Food & Play", "Swasth rehne ke 4 slides order mein lagao!", [("1. Toothbrush", "brush"), ("2. Seb (Apple)", "apple"), ("3. Aam (Mango)", "mango"), ("4. Football", "ball")], "age_3_5", 4, 8, "Easy", "school"),
        ("puz_19", "Ocean & Sky Safari", "Samundar se aasman tak 4 slides order mein sajao!", [("1. Machhli", "fish"), ("2. Samundar", "ocean"), ("3. Hawai Jahaz", "plane"), ("4. Indradhanush", "rainbow")], "age_5_8", 5, 9, "Medium", "water_park"),
        ("puz_20", "Ancient to Modern India", "Prachin se aadhunik 4 slides sahi sequence mein lagao!", [("1. Dinosaur", "dino"), ("2. Qutub Minar", "qutub"), ("3. Taj Mahal", "taj"), ("4. Airplane", "plane")], "age_9_12", 8, 12, "Hard", "museum"),
    ]
    for idx, (pid, title, prompt, slides, ag, amin, amax, diff, wtag) in enumerate(slide_sets, 1):
        cfg = {
            "mode": "slide_order", "rows": 2, "cols": 2,
            "slides": [{"order": i + 1, "label": lbl, "image_url": IMG[k]} for i, (lbl, k) in enumerate(slides)]
        }
        rows.append({
            "id": pid, "resource_type": "puzzle", "category": "Puzzles",
            "class_level": "LKG" if ag == "age_3_5" else ("Class 2" if ag == "age_5_8" else "Class 4"),
            "age_group_id": ag, "age_min": amin, "age_max": amax, "language": "hinglish",
            "difficulty": diff, "tags": f"puzzle,slide_order,{wtag}", "title": title,
            "prompt_text": prompt, "options_json": json.dumps([s[0] for s in slides]),
            "option_images_json": "[]", "puzzle_config_json": json.dumps(cfg),
            "accepted_answers_json": "[]", "correct_index": 0,
            "hint_text": "Do slides par tap karke unki jagah swap karo (1 → 2 → 3 → 4)!",
            "explanation": f"Shabash Superstar! {title} bilkul sahi order mein saj gaya!",
            "story_content": "", "moral_text": "", "image_url": IMG[slides[0][1]],
            "emoji": "🧩", "reward_stars": 5, "world_tag": wtag, "sort_order": idx
        })

    # 20 x Photo Slice Jigsaw Puzzles (2x2 & 3x2)
    jigsaw_items = [
        ("puz_21", "Sher (Lion) Jigsaw", "lion", 2, 2, "Easy"),
        ("puz_22", "Haathi (Elephant) Jigsaw", "elephant", 2, 2, "Easy"),
        ("puz_23", "Baagh (Tiger) Jigsaw", "tiger", 2, 2, "Easy"),
        ("puz_24", "Mor (Peacock) Jigsaw", "peacock", 2, 2, "Easy"),
        ("puz_25", "Khargosh (Rabbit) Jigsaw", "rabbit", 2, 2, "Easy"),
        ("puz_26", "Bandar (Monkey) Jigsaw", "monkey", 2, 2, "Easy"),
        ("puz_27", "Billi (Cat) Jigsaw", "cat", 2, 2, "Easy"),
        ("puz_28", "Kutta (Dog) Jigsaw", "dog", 2, 2, "Easy"),
        ("puz_29", "Gaaye (Cow) Jigsaw", "cow", 2, 2, "Easy"),
        ("puz_30", "Aam (Mango) Jigsaw", "mango", 2, 2, "Easy"),
        ("puz_31", "Seb (Apple) Jigsaw", "apple", 2, 2, "Easy"),
        ("puz_32", "Titli (Butterfly) Jigsaw", "butterfly", 2, 2, "Easy"),
        ("puz_33", "Kachhua (Turtle) Jigsaw", "turtle", 2, 2, "Medium"),
        ("puz_34", "Machhli (Fish) Jigsaw", "fish", 2, 2, "Medium"),
        ("puz_35", "Taj Mahal 3×2 Jigsaw", "taj", 3, 2, "Medium"),
        ("puz_36", "Lal Qila 3×2 Jigsaw", "redfort", 3, 2, "Medium"),
        ("puz_37", "Dinosaur 3×2 Jigsaw", "dino", 3, 2, "Medium"),
        ("puz_38", "Airplane 3×2 Jigsaw", "plane", 3, 2, "Medium"),
        ("puz_39", "Rainbow 3×2 Jigsaw", "rainbow", 3, 2, "Hard"),
        ("puz_40", "Full Moon 3×2 Jigsaw", "moon", 3, 2, "Hard"),
    ]
    for idx, (pid, title, ikey, r, c, diff) in enumerate(jigsaw_items, 21):
        ag = "age_3_5" if diff == "Easy" else ("age_5_8" if diff == "Medium" else "age_9_12")
        cfg = {"mode": "jigsaw_grid", "rows": r, "cols": c, "slides": []}
        rows.append({
            "id": pid, "resource_type": "puzzle", "category": "Puzzles",
            "class_level": "LKG" if diff == "Easy" else "Class 2",
            "age_group_id": ag, "age_min": 3 if diff == "Easy" else 6, "age_max": 12,
            "language": "hinglish", "difficulty": diff, "tags": "puzzle,jigsaw",
            "title": title, "prompt_text": f"{title}: Photo ke tukdon ko swap karke poori tasveer banao!",
            "options_json": "[]", "option_images_json": "[]", "puzzle_config_json": json.dumps(cfg),
            "accepted_answers_json": "[]", "correct_index": 0,
            "hint_text": "Do tukdon par tap karke unhe aapas mein swap karo!",
            "explanation": f"Wah! Aapne {title} poora solve kar diya!",
            "story_content": "", "moral_text": "", "image_url": IMG[ikey],
            "emoji": "🖼️", "reward_stars": 5, "world_tag": "zoo", "sort_order": idx
        })

    # 10 x Visual Riddle Puzzles (Paheliyan with 4 distinct option images)
    riddles = [
        ("puz_41", "Paheli: Katori pe Katora!", "Katori pe katora, beta baap se bhi gora — batao kya?", [("Nariyal (Coconut)", "coconut"), ("Seb (Apple)", "apple"), ("Aam (Mango)", "mango"), ("Gend (Ball)", "ball")], 0, "Iske andar meetha paani aur safed malai hoti hai!"),
        ("puz_42", "Paheli: Din mein Chhupa, Raat mein Chamka!", "Din mein so jata hoon, raat ko chamak kar roshni deta hoon!", [("Sooraj", "sun"), ("Chanda (Moon)", "moon"), ("Baadal", "clouds"), ("Indradhanush", "rainbow")], 1, "Sab bachhe mujhe Mama kehte hain!"),
        ("puz_43", "Paheli: Na Haath Na Pair!", "Na haath hain na pair, phir bhi aasman mein tairta hoon aur baarish laata hoon!", [("Hawai Jahaz", "plane"), ("Titli", "butterfly"), ("Baadal (Clouds)", "clouds"), ("Mor", "peacock")], 2, "Main safed aur kaale rang ka hota hoon!"),
        ("puz_44", "Paheli: Jungle ka Raja!", "Meri dahaad door tak sunai deti hai, sab mujhe Raja kehte hain!", [("Billi", "cat"), ("Kutta", "dog"), ("Khargosh", "rabbit"), ("Sher (Lion)", "lion")], 3, "Gardan par lambe sunehre baal!"),
        ("puz_45", "Paheli: Paani mein Rehti Hoon!", "Haath lagao toh dar jaungi, bahar nikalo toh mar jaungi!", [("Machhli (Fish)", "fish"), ("Kachhua", "turtle"), ("Chinti", "ant"), ("Bandar", "monkey")], 0, "Main paani ki rani hoon!"),
        ("puz_46", "Paheli: 7 Rangon ka Pul!", "Baarish aur dhoop ke milne par aasman mein 7 rangon ka pul banta hoon!", [("Taare", "stars"), ("Indradhanush (Rainbow)", "rainbow"), ("Chanda", "moon"), ("Sunset", "sunset")], 1, "VIBGYOR mere 7 rang hain!"),
        ("puz_47", "Paheli: Baarish mein Naachne wala!", "Baadal dekhte hi apne rang-birange pankh faila kar naachta hoon!", [("Kauwa", "crow"), ("Kabootar", "pigeon"), ("Mor (Peacock)", "peacock"), ("Titli", "butterfly")], 2, "Main Bharat ka Rashtriya Pakshi hoon!"),
        ("puz_48", "Paheli: Hara Rang, Chhota Kisan!", "Bina paise liye sabko Oxygen aur chhaon deta hoon!", [("Ghar", "house"), ("Gend", "ball"), ("Toothbrush", "brush"), ("Ped / Jungle", "forest")], 3, "Mere patte hare hote hain!"),
        ("puz_49", "Paheli: Peeth par Apna Ghar!", "Main jahan bhi jata hoon apna mazboot ghar apni peeth par lekar chalta hoon!", [("Kachhua (Turtle)", "turtle"), ("Haathi", "elephant"), ("Baagh", "tiger"), ("Gaaye", "cow")], 0, "Maine khargosh ko race mein haraya tha!"),
        ("puz_50", "Paheli: Meetha Peela Raja!", "Garmiyon mein aata hoon, sab bachhon ka pyaara Phalon ka Raja hoon!", [("Seb", "apple"), ("Aam (Mango)", "mango"), ("Nariyal", "coconut"), ("Kamal", "lotus")], 1, "Mera rang peela hota hai!"),
    ]
    for idx, (pid, title, prompt, opts, cidx, hint) in enumerate(riddles, 41):
        labels = [o[0] for o in opts]
        imgs = [IMG[o[1]] for o in opts]
        rows.append({
            "id": pid, "resource_type": "puzzle", "category": "Puzzles", "class_level": "Class 1",
            "age_group_id": "age_5_8", "age_min": 4, "age_max": 9, "language": "hinglish",
            "difficulty": "Easy", "tags": "puzzle,riddle,paheli", "title": title,
            "prompt_text": prompt, "options_json": json.dumps(labels),
            "option_images_json": json.dumps(imgs), "puzzle_config_json": '{"mode":"quiz"}',
            "accepted_answers_json": json.dumps([labels[cidx].lower()]), "correct_index": cidx,
            "hint_text": hint, "explanation": f"Shabash! Sahi jawab hai: {labels[cidx]}!",
            "story_content": "", "moral_text": "", "image_url": imgs[cidx],
            "emoji": "🧠", "reward_stars": 4, "world_tag": "jungle", "sort_order": idx
        })
    return rows

def build_stories():
    story_specs = [
        ("st_01", "Sher aur Nanha Chuha", "lion", "age_3_5", "Easy", "Ek jungle mein so rahe sher par nanha chuha kood gaya. Sher ne daya karke use chhod diya. Kuch din baad sher jaal mein phans gaya toh chuhe ne apne tez daanton se jaal kaat kar sher ko bachaya.", "Daya kabhi vyarth nahi jaati!"),
        ("st_02", "Pyaasa Kauwa aur Matka", "crow", "age_3_5", "Easy", "Garmi mein ek pyaase kauwe ko thode paani wala matka mila. Usne chonch se chhote kankad matke mein daale. Paani upar aa gaya aur kauwe ne jee bhar kar paani piya.", "Jahan chah wahan raah — buddhi se har mushkil aasan hoti hai!"),
        ("st_03", "Kachhua aur Khargosh ki Race", "turtle", "age_3_5", "Easy", "Tez khargosh ko apni chaal par ghamand tha. Race ke beech mein woh so gaya, par kachhua bina ruke dheere-dheere chalta raha aur race jeet gaya.", "Lagatar mehnat se hamesha jeet milti hai!"),
        ("st_04", "Chatur Bandar aur Magarmachh", "monkey", "age_5_8", "Easy", "Nadi kinare jamun ke ped par rehne wale bandar ne apni samajhdari se magarmachh ko kaha ki uska dil ped par rakha hai aur apni jaan bacha li.", "Mushkil samay mein shaant dimaag se sochna chahiye!"),
        ("st_05", "Imaandar Lakadhara", "forest", "age_5_8", "Easy", "Nadi mein lohe ki kulhadi girne par jalpari ne sone aur chandi ki kulhadi dikhayi, par lakadhare ne sirf apni lohe ki kulhadi maangi. Khush hokar pari ne teeno de di.", "Imaandari sabse bada gun hai!"),
        ("st_06", "Chhote Haathi ka Rescue", "elephant", "age_3_5", "Easy", "Jungle mein bhatak gaye chhote haathi ko Puruva aur bandar ne mitti ke bade footprints aur toote patton ka peecha karke uski maa se milaya.", "Milkar kaam karne se har mushkil hal hoti hai!"),
        ("st_07", "Titli ke Rang-Birange Pankh", "butterfly", "age_3_5", "Easy", "Ek chhoti caterpillar sabko dekh kar udas thi, par dhairy rakhne ke baad woh sabse sundar rang-birangi titli ban kar bagiche mein udne lagi.", "Sabr aur samay se sundar badlav aata hai!"),
        ("st_08", "Mor ka Baarish Dance", "peacock", "age_3_5", "Easy", "Garmi se pareshan jungle ke sabhi jaanwaron ko khush karne ke liye mor ne kaale baadal aate hi apna shandar dance kiya aur sab jhoom uthe.", "Khushi baatne se doguni ho jaati hai!"),
        ("st_09", "Mehanti Chinti aur Tidda", "ant", "age_5_8", "Easy", "Garmi bhar chinti ne sardi ke liye dana jama kiya jabki tidda khelta raha. Sardi aane par chinti ne tidda ki madad ki aur use mehnat ka mahatva sikhaya.", "Kal ki taiyari aaj karni chahiye!"),
        ("st_10", "Safed Kabootar aur Jaal", "pigeon", "age_5_8", "Easy", "Shikari ke jaal mein phanse kabootaron ne ek saath pankh phadphada kar poora jaal uda liya aur apne chuhe dost se katwa kar azaad ho gaye.", "Ekta mein bahut badi shakti hoti hai!"),
        ("st_11", "Birbal ki Khichdi", "palace", "age_5_8", "Medium", "Akbar ko sabak sikhane ke liye Birbal ne handi ko aag se bahut upar tanga aur bataya ki jab door ke diye se garmi nahi milti toh khichdi kaise pakegi.", "Chaturai aur tark se sachai saabit hoti hai!"),
        ("st_12", "Jaadui Aam ka Ped", "mango", "age_3_5", "Easy", "Gaon ke bachhon ne milkar ek chhote aam ke paudhe ko roz paani diya. Kuch saalon mein usne sabko meethhe aam aur thandi chhaon di.", "Prakriti ki sewa karne par woh humein anmol uphaar deti hai!"),
        ("st_13", "Chanda Mama ki Sair", "moon", "age_3_5", "Easy", "Sapne mein Puruva ek chamkile rocket mein baith kar Chanda Mama ke paas gayi, jahan taaron ne use twinkle-twinkle geet sunaya.", "Sapne dekhna aur unhe poora karna bahut mazedaar hai!"),
        ("st_14", "Sooraj aur Hawa ki Shart", "sun", "age_5_8", "Easy", "Hawa ne tez chal kar yatri ka coat utarne ki koshish ki par fail rahi. Sooraj ne pyaar se halki garmi di aur yatri ne khud coat utar diya.", "Pyaar aur namrata taqat se badi hoti hai!"),
        ("st_15", "Indradhanush ke 7 Dost", "rainbow", "age_3_5", "Easy", "Saaton rang aapas mein lad rahe the ki kaun sabse best hai. Baarish ne unhe saath milkar aasman mein Indradhanush banaya aur sab khush ho gaye.", "Har koi apni jagah khaas hota hai!"),
        ("st_16", "Subah Brush karne wala Champ", "brush", "age_3_5", "Easy", "Aarav roz subah-shaam 2 minute brush karta tha, isliye cavity ke keede uske moti jaise chamkile daanton se dar kar bhaag gaye.", "Roz 2 baar brush karne se daant mazboot rehte hain!"),
        ("st_17", "Wafadaar Kutta Moti", "dog", "age_3_5", "Easy", "Moti roz subah school bus tak bachhon ko chhodne jata aur shaam ko pooch hilate hue unka swagat karta tha.", "Jaanwaron se pyaar karne par woh sacche dost ban jaate hain!"),
        ("st_18", "Billi aur Doodh ka Katora", "cat", "age_3_5", "Easy", "Chhoti billi ne apna doodh bhookhe puppy ke saath baant kar piya aur dono pakke dost ban gaye.", "Sharing is caring — baat kar khane mein alag maza hai!"),
        ("st_19", "Gaaye Mata aur Meetha Doodh", "cow", "age_3_5", "Easy", "Gaon ki pyari gaaye Gauri sabhi bachhon ko taaza doodh deti thi jisse bachhe sehatmand aur taakatwar bante the.", "Paushtik bhojan humein strong banata hai!"),
        ("st_20", "Baagh ki Dosti", "tiger", "age_5_8", "Medium", "Jungle ke naye baagh Shera ne sabhi chhote jaanwaron ko vachan diya ki woh jungle ki raksha karega aur sab milkar shanti se rahe.", "Taqat ka istemal hamesha raksha ke liye karna chahiye!"),
        ("st_21", "Khargosh ki Chalaki", "rabbit", "age_5_8", "Easy", "Nanha khargosh ghamandi sher ko kuen ke paas le gaya jahan sher apni hi parchhai dekh kar dar gaya aur jungle surakshit ho gaya.", "Akal badi ya bhains — buddhi sabse badi taqat hai!"),
        ("st_22", "Machhli aur Samundar ki Safai", "fish", "age_5_8", "Easy", "Chhoti machhli Meenu ne sabhi bachhon se kaha ki nadi aur samundar mein plastic na phenkein taaki jal ke jeev khush rahein.", "Paani aur paryavaran ko saaf rakhna hamara farz hai!"),
        ("st_23", "Taj Mahal ki Kahani", "taj", "age_5_8", "Medium", "Puruva ne bachhon ko Agra ke Taj Mahal ki sair karayi aur bataya ki yeh safed sangmarmar se bana hai aur chandni raat mein chamakta hai.", "Bharat ki virasat par humein garv hona chahiye!"),
        ("st_24", "Lal Qila aur Tiranga", "redfort", "age_5_8", "Medium", "15 August ki subah Delhi ke Lal Qile par Tiranga lehrate dekh kar bachhon ne deshbhakti ka geet gaya aur desh ki sewa ka sankalp liya.", "Apne desh se pyaar aur samman karna chahiye!"),
        ("st_25", "Qutub Minar ka Rahasya", "qutub", "age_9_12", "Medium", "Delhi ke Qutub Minar ke paas khade Iron Pillar ko dekh kar bachhe hairan reh gaye kyunki 1600 saal baad bhi usme jung nahi laga!", "Prachin Bharat ka vigyan bahut unnat tha!"),
        ("st_26", "Dinosaur Park ka Sapna", "dino", "age_5_8", "Easy", "Museum mein T-Rex ka kankal dekh kar Rohan ne jana ki karodon saal pehle ek vishal asteroid takrane se dinosaurs gayab ho gaye the.", "Itihaas aur vigyan janna bahut romanchak hai!"),
        ("st_27", "Hawai Jahaz kaise Udta hai?", "plane", "age_5_8", "Medium", "Puruva ne paper plane banakar dikhaya ki hawa ke dabaav (lift) aur tez engine ki madad se bhari hawai jahaz aasman mein udta hai.", "Har sawal ke peeche ek mazedaar science hota hai!"),
        ("st_28", "Taaron ki Duniya", "stars", "age_5_8", "Medium", "Chhat par baith kar Puruva ne bataya ki taare asal mein bahut bade chamkile sooraj hain jo humse karodon kilometer door hain.", "Jigyasa humein naye raaz sikhati hai!"),
        ("st_29", "Baadal kaise Bante hain?", "clouds", "age_5_8", "Medium", "Sooraj ki garmi se samundar ka paani bhaap ban kar upar jata hai aur thanda hokar baadal banata hai, phir baarish bankar barasta hai.", "Water cycle se Dharti par paani bana rehta hai!"),
        ("st_30", "Samundar ka Khara Paani", "ocean", "age_9_12", "Medium", "Nadiyan pahadon ki chattanon se namak bahakar samundar mein laati hain, isliye samundar ka paani khara hota hai.", "Prakriti ke niyam adbhut hote hain!"),
        ("st_31", "Seb aur Newton ki Kahani", "apple", "age_9_12", "Medium", "Ped se girte seb ko dekh kar Newton ne socha ki yeh neeche hi kyun gira — aur yahin se Gravity (Gurutvakarshan) ki khoj hui!", "Kyu aur kaise poochna bade aavishkar ki shuruat hai!"),
        ("st_32", "Kamal ka Phool aur Keechad", "lotus", "age_5_8", "Easy", "Keechad mein ughne ke bawajood Kamal ka phool hamesha saaf aur sundar rehta hai kyunki uske patton par paani nahi tikta.", "Kaisi bhi paristhiti ho, humein apni achhai banaye rakhni chahiye!"),
        ("st_33", "Chhote Paudhe ka Janamdin", "plant", "age_3_5", "Easy", "Meera ne apne janamdin par cake ke saath ek naya paudha lagaya aur roz uski dekhbhal ki.", "Har janamdin par ek ped lagana sabse bada uphaar hai!"),
        ("st_34", "Hare Patton ka Kitchen", "leaf", "age_5_8", "Medium", "Puruva ne bataya ki ped ke hare patte sooraj ki roshni, paani aur hawa se poora khana banate hain jise Photosynthesis kehte hain.", "Ped-paudhe hamari Dharti ke jeevan data hain!"),
        ("st_35", "Nariyal ka Meetha Paani", "coconut", "age_3_5", "Easy", "Garmi mein samundar kinare thanda nariyal paani pee kar Puruva aur uske doston ko turant taazgi aur energy mil gayi.", "Natural fruits aur paani cold drinks se kahin behtar hain!"),
        ("st_36", "Football Team ki Jeet", "ball", "age_5_8", "Easy", "Akele goal karne ki bajaye jab sabhi bachhon ne ek-doosre ko pass diya, toh unki team match jeet gayi.", "Teamwork se har khel jeeta ja sakta hai!"),
        ("st_37", "Pyaara Ghar aur Parivar", "house", "age_3_5", "Easy", "Shaam ko sabhi parivar ke sadasyon ne milkar ghar saaf kiya aur saath baith kar kahaniyan suni.", "Parivar ka saath duniya ki sabse badi khushi hai!"),
        ("st_38", "Shaam ka Sunehra Sunset", "sunset", "age_3_5", "Easy", "Shaam ko aasman narangi aur laal rang ka ho gaya, pakshi apne ghonsle mein lautne lage aur sabne din ke liye thank you kaha.", "Har shaam humein sukoon aur shukrguzari sikhati hai!"),
        ("st_39", "Space Station ki Sair", "space", "age_9_12", "Hard", "Antariksh mein gravity kam hone ke karan astronauts hawa mein tairte hain aur Dharti ko neeli gend ki tarah dekhte hain.", "Vigyan aur mehnat se insaan antariksh tak pahunch gaya!"),
        ("st_40", "Birbal ki Jaadui Chhadi", "palace", "age_5_8", "Medium", "Chori pakadne ke liye Birbal ne sabko barabar chhadiyan di aur kaha chor ki chhadi 2 inch badhegi. Dar kar chor ne apni chhadi kaat di aur pakda gaya!", "Sachai hamesha saamne aa hi jaati hai!"),
        ("st_41", "Sher ki Gufa ka Raaz", "lion", "age_5_8", "Medium", "Lomdi ne gufa ke bahar andar jaane wale panjon ke nishaan dekhe par bahar aane wale nahi, aur samajh gayi ki andar sher hai!", "Aankhen aur dimaag khula rakhne se khatre se bacha ja sakta hai!"),
        ("st_42", "Haathi aur Darzi", "elephant", "age_5_8", "Easy", "Roz kela dene wale darzi ne ek din mazak mein haathi ko sui chubho di, par baad mein maafi maangne par haathi ne use maaf kar diya aur phir dost ban gaye.", "Maafi maangna aur maaf karna dono mahan gun hain!"),
        ("st_43", "Bandar aur Topiwala", "monkey", "age_3_5", "Easy", "Ped par baithe bandaron ne topiwale ki saari topiyan pehen li. Topiwale ne apni topi zameen par phenki toh nakalchi bandaron ne bhi saari topiyan neeche phenk di!", "Samajhdari se bina lade kaam ban jata hai!"),
        ("st_44", "Dono Billiyan aur Roti", "cat", "age_5_8", "Easy", "Roti ke liye lad rahi do billiyon ka fayda chalaak bandar ne utha liya. Tab billiyon ne seekha ki aapas mein ladna nahi chahiye.", "Aapas mein ladne se teesra fayda uthata hai!"),
        ("st_45", "Puruva ka Jungle School", "forest", "age_3_5", "Easy", "Jungle ke naye school mein haathi ne ginti sikhayi, mor ne drawing aur tote ne meethhe bol bolna sikhaya.", "Seekhna sabse mazedaar khel hai!"),
        ("st_46", "Kachhue ki Nayi Dosti", "turtle", "age_3_5", "Easy", "Talaab ke kachhue aur hiran ne milkar apne dost kauwe ko shikari se bachaya aur sab milkar khushi se rahe.", "Sacche dost mushkil waqt mein kaam aate hain!"),
        ("st_47", "Chinti ka Bada Sapna", "ant", "age_5_8", "Easy", "Chhoti chinti ne bade pahad par chadhne ki thani; kai baar phisalne ke baad bhi haar nahi maani aur shikhar par pahunch gayi.", "Koshish karne walon ki kabhi haar nahi hoti!"),
        ("st_48", "Titli aur Baarish ki Boond", "butterfly", "age_3_5", "Easy", "Baarish aane par bade kamal ke patte ne chhoti titli ko chhata bankar bheegne se bachaya.", "Doosron ki madad karna sabse achhi aadat hai!"),
        ("st_49", "Kutta aur Uski Parchhai", "dog", "age_5_8", "Easy", "Pul par chalte kutte ne paani mein apni parchhai ko doosra kutta samajh kar bhaunka aur apni roti kho di. Tab usne seekha ki lalach buri bala hai.", "Lalach karne se apna bhi nuksaan hota hai!"),
        ("st_50", "Puruva ka Star Jar Celebration", "stars", "age_3_5", "Easy", "Jab bachhe ne 50 quizzes, puzzles aur stories poori ki, toh Puruva ne uske liye chamakta Golden Star Jar khola aur poora jungle taalio se goonj utha!", "Har roz thoda seekhne se aap superstar bante ho!"),
    ]
    rows = []
    for idx, (sid, title, ikey, ag, diff, body, moral) in enumerate(story_specs, 1):
        rows.append({
            "id": sid, "resource_type": "story", "category": "Stories",
            "class_level": "LKG" if ag == "age_3_5" else ("Class 2" if ag == "age_5_8" else "Class 4"),
            "age_group_id": ag, "age_min": 3 if ag == "age_3_5" else (5 if ag == "age_5_8" else 8),
            "age_max": 6 if ag == "age_3_5" else (9 if ag == "age_5_8" else 12),
            "language": "hinglish", "difficulty": diff, "tags": "story,moral",
            "title": title, "prompt_text": f"Chalo '{title}' ki pyari kahani sunte hain!",
            "options_json": "[]", "option_images_json": "[]", "puzzle_config_json": "{}",
            "accepted_answers_json": "[]", "correct_index": 0,
            "hint_text": moral, "explanation": moral,
            "story_content": body, "moral_text": moral, "image_url": IMG[ikey],
            "emoji": "📖", "reward_stars": 4, "world_tag": "jungle", "sort_order": idx
        })
    return rows

def main():
    all_rows = build_quizzes() + build_puzzles() + build_stories()
    lines = ["BEGIN;"]
    for r in all_rows:
        lines.append(
            "INSERT INTO kids_learning_resource "
            "(id, resource_type, category, class_level, age_group_id, age_min, age_max, language, difficulty, tags, "
            "title, prompt_text, options_json, option_images_json, puzzle_config_json, accepted_answers_json, correct_index, "
            "hint_text, explanation, story_content, moral_text, image_url, emoji, reward_stars, world_tag, sort_order, is_active, updated_at) "
            f"VALUES ({sql_str(r['id'])}, {sql_str(r['resource_type'])}, {sql_str(r['category'])}, {sql_str(r['class_level'])}, "
            f"{sql_str(r['age_group_id'])}, {r['age_min']}, {r['age_max']}, {sql_str(r['language'])}, {sql_str(r['difficulty'])}, "
            f"{sql_str(r['tags'])}, {sql_str(r['title'])}, {sql_str(r['prompt_text'])}, "
            f"{sql_str(r['options_json'])}::jsonb, {sql_str(r['option_images_json'])}::jsonb, {sql_str(r['puzzle_config_json'])}::jsonb, "
            f"{sql_str(r['accepted_answers_json'])}::jsonb, {r['correct_index']}, {sql_str(r['hint_text'])}, {sql_str(r['explanation'])}, "
            f"{sql_str(r['story_content'])}, {sql_str(r['moral_text'])}, {sql_str(r['image_url'])}, {sql_str(r['emoji'])}, "
            f"{r['reward_stars']}, {sql_str(r['world_tag'])}, {r['sort_order']}, TRUE, now()) "
            "ON CONFLICT (id) DO UPDATE SET "
            "category=EXCLUDED.category, class_level=EXCLUDED.class_level, age_group_id=EXCLUDED.age_group_id, "
            "age_min=EXCLUDED.age_min, age_max=EXCLUDED.age_max, difficulty=EXCLUDED.difficulty, tags=EXCLUDED.tags, "
            "title=EXCLUDED.title, prompt_text=EXCLUDED.prompt_text, options_json=EXCLUDED.options_json, "
            "option_images_json=EXCLUDED.option_images_json, puzzle_config_json=EXCLUDED.puzzle_config_json, "
            "accepted_answers_json=EXCLUDED.accepted_answers_json, correct_index=EXCLUDED.correct_index, "
            "hint_text=EXCLUDED.hint_text, explanation=EXCLUDED.explanation, story_content=EXCLUDED.story_content, "
            "moral_text=EXCLUDED.moral_text, image_url=EXCLUDED.image_url, emoji=EXCLUDED.emoji, "
            "reward_stars=EXCLUDED.reward_stars, world_tag=EXCLUDED.world_tag, sort_order=EXCLUDED.sort_order, updated_at=now();"
        )
    lines.append("COMMIT;")
    lines.append("SELECT resource_type, COUNT(*) FROM kids_learning_resource WHERE is_active = TRUE GROUP BY resource_type ORDER BY resource_type;")
    sql = "\n".join(lines)
    proc = subprocess.run(
        ["docker", "exec", "-i", "puruva_postgres", "psql", "-U", "pruva", "-d", "pruva_voice"],
        input=sql, text=True, capture_output=True, encoding="utf-8"
    )
    print(proc.stdout[-800:])
    if proc.returncode != 0:
        print("ERR:", proc.stderr)
        raise SystemExit(proc.returncode)

if __name__ == "__main__":
    main()
