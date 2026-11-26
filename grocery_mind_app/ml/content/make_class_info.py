"""Writes class_info.json: the info card the app shows for every class.

Nutrition is per 100 g (per 100 ml for drinks), rounded, from typical
USDA FoodData Central values. It is a rough guide only - packaged foods vary
by brand, so the app tells the user to check the label.
Columns: key, urdu (Roman Urdu name), kcal, carbs, protein, fat, fibre, about, tip
"""
import json, os

ROWS = [
# Fruit
("Apple","Seb",52,14,0.3,0.2,2.4,"Crunchy fruit, red, green or yellow.","Keep in the fridge; it stays crisp for weeks."),
("Pear","Nashpati",57,15,0.4,0.1,3.1,"Sweet, juicy fruit with a narrow top.","Ripen on the counter, then move to the fridge."),
("Melon","Kharbooza",34,8,0.8,0.2,0.9,"Sweet melon such as cantaloupe, galia or honeydew.","Whole: room temperature. Cut: cover and chill, eat in 3 days."),
("Watermelon","Tarbooz",30,8,0.6,0.2,0.4,"Big green fruit with red, watery flesh.","Whole keeps a week at room temperature; chill once cut."),
("Orange","Malta",47,12,0.9,0.1,2.4,"Round citrus fruit, rich in vitamin C.","Lasts 1-2 weeks in the fridge."),
("Mandarin","Kinnow",53,13,0.8,0.3,1.8,"Small, easy-to-peel citrus fruit.","Keep cool; eat within a week once soft."),
("Lemon","Leemu",29,9,1.1,0.3,2.8,"Sour yellow citrus, used for juice and flavour.","Fridge in a closed bag keeps it juicy for weeks."),
("Lime","Kaghzi leemu",30,11,0.7,0.2,2.8,"Small green citrus, sour and fragrant.","Fridge; use before the skin turns hard."),
("Grapefruit","Chakotra",42,11,0.8,0.1,1.6,"Large citrus, a little bitter. Can affect some medicines.","Fridge, up to 3 weeks."),
("Avocado","Avocado (makhan phal)",160,9,2.0,15,7.0,"Creamy fruit full of healthy fats.","Ripen at room temperature; ripe ones go in the fridge."),
("Banana","Kela",89,23,1.1,0.3,2.6,"Soft, sweet fruit, quick energy.","Room temperature, away from other fruit."),
("Kiwi","Kiwi",61,15,1.1,0.5,3.0,"Brown fuzzy skin, green flesh with tiny seeds.","Ripen on the counter; ripe ones last a week in the fridge."),
("Mango","Aam",60,15,0.8,0.4,1.6,"Sweet tropical fruit, the king of fruits.","Ripen at room temperature; chill only when ripe."),
("Nectarine","Shaftalu (chikna)",44,11,1.1,0.3,1.7,"Like a peach but with smooth skin.","Ripen on the counter, then fridge for a few days."),
("Passion Fruit","Passion fruit",97,23,2.2,0.7,10.4,"Purple shell, tangy seeds and pulp inside.","Ready when wrinkly; fridge up to a week."),
("Peach","Aaroo",39,10,0.9,0.3,1.5,"Soft fruit with fuzzy skin and a stone.","Ripen on the counter; handle gently."),
("Papaya","Papita",43,11,0.5,0.3,1.7,"Orange tropical fruit, good for digestion.","Ripen at room temperature; cut papaya in the fridge."),
("Pineapple","Ananas",50,13,0.5,0.1,1.4,"Spiky tropical fruit, sweet and tangy.","Eat within 2-3 days; cut pieces in the fridge."),
("Plum","Aloo bukhara",46,11,0.7,0.3,1.4,"Small juicy fruit with a stone.","Fridge once ripe, up to 5 days."),
("Pomegranate","Anar",83,19,1.7,1.2,4.0,"Hard skin full of juicy red seeds.","Whole keeps for weeks in the fridge."),
# Vegetables
("Tomato","Tamatar",18,3.9,0.9,0.2,1.2,"Red, juicy, used in almost every dish.","Room temperature for taste; fridge only when very ripe."),
("Potato","Aloo",77,17,2.0,0.1,2.2,"Starchy tuber, boiled, fried or baked.","Cool, dark place; not with onions. Don't eat green parts."),
("Sweet Potato","Shakarkandi",86,20,1.6,0.1,3.0,"Sweet orange or purple tuber.","Cool, dry place, not the fridge."),
("Bell Pepper","Shimla mirch",26,6,1.0,0.3,2.1,"Crunchy pepper, green, red, yellow or orange.","Fridge drawer, up to a week."),
("Asparagus","Asparagus",20,3.9,2.2,0.1,2.1,"Green spears, tender tips.","Stand in a glass of water in the fridge."),
("Aubergine","Baingan",25,6,1.0,0.2,3.0,"Purple vegetable, soft when cooked.","Cool place, use within a few days."),
("Mushroom","Khumbi",22,3.3,3.1,0.3,1.0,"Fungus with a cap, savoury taste.","Paper bag in the fridge, not plastic."),
("Cabbage","Band gobhi",25,6,1.3,0.1,2.5,"Round head of tight leaves.","Whole cabbage keeps 2+ weeks in the fridge."),
("Carrot","Gajar",41,10,0.9,0.2,2.8,"Orange root, sweet and crunchy.","Cut off green tops; fridge in a bag."),
("Cucumber","Kheera",15,3.6,0.7,0.1,0.5,"Cool, watery salad vegetable.","Fridge, wrapped; eat within a week."),
("Garlic","Lehsan",149,33,6.4,0.5,2.1,"Strong-smelling bulb made of cloves.","Dry, airy place, not the fridge."),
("Ginger","Adrak",80,18,1.8,0.8,2.0,"Spicy root used in cooking and tea.","Fridge in a bag, or freeze and grate."),
("Leek","Leek (hara pyaz jaisa)",61,14,1.5,0.3,1.8,"Long mild onion with white and green parts.","Fridge, unwashed, up to 2 weeks."),
("Beetroot","Chukandar",43,10,1.6,0.2,2.8,"Deep red root, earthy and sweet.","Cut leaves off; fridge up to 2 weeks."),
("Onion","Pyaz",40,9,1.1,0.1,1.7,"Layered bulb, base of most curries.","Cool, dry, dark place; not with potatoes."),
("Zucchini","Zucchini (tori jaisi)",17,3.1,1.2,0.3,1.0,"Green summer squash, soft skin.","Fridge drawer, use within a week."),
# Dairy & drinks
("Milk","Doodh",61,4.8,3.2,3.3,0,"Cow's milk in a carton or bottle.","Always in the fridge; check the date."),
("Plant Milk","Soya / oat doodh",45,6,1.0,1.5,0.5,"Milk made from soy or oats, no dairy.","Unopened: cupboard. Opened: fridge, 5-7 days."),
("Yoghurt","Dahi",61,4.7,3.5,3.3,0,"Thick fermented milk, plain or flavoured.","Fridge; use by the date on the pot."),
("Sour Cream","Khatti malai",198,4.6,2.4,19,0,"Thick, tangy cream for dips and toppings.","Fridge; close the lid tightly."),
("Sour Milk","Khatta doodh (lassi jaisa)",60,4.0,3.4,3.0,0,"Fermented drinking milk, like a thin lassi.","Fridge; drink before the date."),
("Juice","Juice / ras",45,10,0.7,0.2,0.2,"Fruit juice in a carton.","Fridge after opening; finish within a week."),
# Pantry
("Canned Beans","Lobia (dibba band)",110,20,7.0,0.5,6.0,"Cooked beans in a tin, often kidney beans.","Rinse before use; leftovers in a covered bowl in the fridge."),
("Cake","Cake",370,53,5.0,16,1.0,"Baked sweet, packaged or fresh.","Airtight box; cream cakes in the fridge."),
("Candy","Toffee / mithai",390,95,0,0,0,"Sweets and gummies. Values vary a lot.","Cool, dry place."),
("Cereal","Cereal",380,80,7.0,3.0,4.0,"Breakfast flakes or muesli.","Close the bag tightly so it stays crisp."),
("Chips","Chips",536,53,7.0,35,4.4,"Crisps / potato chips.","Close the bag; eat soon after opening."),
("Chocolate","Chocolate",535,59,7.7,30,3.4,"Chocolate bars and boxes.","Cool, dry place, away from sunlight."),
("Coffee","Coffee",1,0,0.1,0,0,"Coffee beans, ground coffee or capsules (values per 100 ml brewed).","Airtight jar away from light."),
("Canned Corn","Makai / butta (dibba band)",81,19,2.6,1.2,2.0,"Sweet corn kernels in a tin.","Leftovers in a covered bowl in the fridge, 3 days."),
("Canned Fish","Machli (dibba band)",116,0,26,0.8,0,"Tuna or other fish in a tin.","Leftovers in the fridge, 2 days."),
("Flour","Atta / maida",364,76,10,1.0,2.7,"Wheat flour for roti, bread and baking.","Airtight container, cool and dry."),
("Honey","Shehad",304,82,0.3,0,0.2,"Thick, sweet syrup made by bees.","Room temperature; it never really spoils."),
("Jam","Jam",278,69,0.4,0.1,1.0,"Sweet fruit spread.","Fridge after opening."),
("Nuts","Meva / dry fruit",607,21,20,54,7.0,"Almonds, peanuts, cashews and mixes.","Airtight jar; fridge for long storage."),
("Cooking Oil","Tel / ghee",884,0,0,100,0,"Vegetable, olive or sunflower oil.","Closed bottle away from the stove's heat."),
("Pasta","Pasta",371,75,13,1.5,3.2,"Dry pasta: spaghetti, macaroni and more (raw values).","Dry cupboard, closed packet."),
("Rice","Chawal",365,80,7.0,0.7,1.3,"Uncooked rice (raw values).","Airtight container; keep away from insects."),
("Soda","Cold drink",42,10.6,0,0,0,"Fizzy soft drinks in cans or bottles.","Cool place; fridge once opened."),
("Spices","Masala",None,None,None,None,None,"Dried spices and spice mixes.","Airtight jars away from heat and light."),
("Sugar","Cheeni",387,100,0,0,0,"White or brown sugar.","Dry, closed container."),
("Tea","Chai",1,0.3,0,0,0,"Tea bags or loose tea (values per 100 ml brewed, no milk/sugar).","Airtight box away from strong smells."),
("Tomato Sauce","Ketchup / tomato sauce",101,27,1.0,0.1,0.3,"Ketchup, passata or pasta sauce.","Fridge after opening."),
("Vinegar","Sirka",18,0,0,0,0,"Sour liquid for cooking and pickles.","Cupboard; keeps for a very long time."),
("Water","Pani",0,0,0,0,0,"Bottled drinking water.","Cool place, out of direct sun."),
]

here = os.path.dirname(os.path.abspath(__file__))
labels = [l for l in open(os.path.join(here, "..", "artifacts", "labels.txt")).read().splitlines() if l]
cats = {}
import csv
for r in csv.DictReader(open(os.path.join(here, "..", "class_map.csv"))):
    cats[r["label"]] = r["category"]
info = {}
for key, urdu, kcal, carbs, prot, fat, fibre, about, tip in ROWS:
    info[key] = {
        "name": key, "urdu": urdu, "category": cats[key], "about": about, "tip": tip,
        "nutrition": None if kcal is None else {"kcal": kcal, "carbs": carbs, "protein": prot, "fat": fat, "fibre": fibre},
    }
assert sorted(info) == sorted(labels), set(info) ^ set(labels)
json.dump({l: info[l] for l in labels}, open(os.path.join(here, "class_info.json"), "w"), indent=1, ensure_ascii=False)
print(len(info), "classes written")
