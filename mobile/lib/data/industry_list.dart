import 'industries.dart';
import 'models.dart';

const _shop = {BusinessRole.shop};
const _supply = {BusinessRole.supplier, BusinessRole.both};

// What is worth writing down about a product.
const _size = Detail('Size', hint: 'S, M, L', onName: true, many: true);
const _shoeSize = Detail('Shoe size', hint: '6, 7, 8', onName: true, many: true);
const _colour = Detail('Colour', hint: 'Blue', onName: true, many: true);
const _flavour = Detail('Flavour', hint: 'Vanilla, Chocolate', onName: true, many: true);
const _weight = Detail('Weight or size', hint: '100 g, 250 g', onName: true, many: true);
const _brand = Detail('Brand', hint: 'e.g. Samsung');
const _model = Detail('Model', hint: 'e.g. A15');
const _warranty = Detail('Warranty', hint: '6 months', onName: true);
const _serial = Detail('Serial or IMEI number');
const _material = Detail('Made of', hint: 'e.g. teak, cotton');
const _batch = Detail('Batch number');
const _measure = Detail('Measurements', hint: 'e.g. 6 x 4 ft', onName: true);
const _grade = Detail('Grade', hint: 'A, B', onName: true, many: true);
const _thick = Detail('Thickness', hint: 'e.g. 150 gauge', onName: true);
const _pages = Detail('Pages', hint: '80, 120, 200', onName: true, many: true);
const _fits = Detail('Fits which vehicle', hint: 'e.g. Bajaj, Alto');
const _karat = Detail('Karat or metal', hint: '22K', onName: true);
const _age = Detail('For age', hint: 'e.g. 3 years and up');
const _time = Detail('Time it takes', hint: 'e.g. 30 minutes');
const _caught = Detail('Where it is from', hint: 'e.g. Negombo');
const _packSize = Detail('How many in a pack', hint: 'e.g. 12');

// What is worth writing on a bill.
const _bVehicle = Detail('Vehicle number', hint: 'CAB-1234');
const _bKm = Detail('Kilometres now');
const _bProblem = Detail('What is wrong');
const _bItem = Detail('What they gave you', hint: 'e.g. Samsung TV, 32 inch');
const _bReady = Detail('Ready on', date: true);
const _bMeasure = Detail('Their measurements', hint: 'e.g. chest 38, waist 32');
const _bLorry = Detail('Lorry or van number');
const _bDriver = Detail('Driver');
const _bPo = Detail('Their order number');
const _bEvent = Detail('What is the event', hint: 'e.g. wedding, almsgiving');
const _bPeople = Detail('How many people');
const _bBy = Detail('Done by', hint: 'Who did the work');
const _bMessage = Detail('Words to write on it', hint: 'e.g. Happy birthday Nimal');
const _bSite = Detail('Where to deliver');
const _bCrates = Detail('Crates or trays to bring back');
const _bStudent = Detail('Student name');
const _bMonth = Detail('For which month', hint: 'e.g. January');
const _bImei = Detail('IMEI number');
const _bPieces = Detail('How many pieces');
const _bDesign = Detail('Design', hint: 'What should be printed or made');
const _bCans = Detail('Empty bottles returned');
const _bAddress = Detail('Card message', hint: 'Words for the card');

/// Monthly costs special to an industry, added to the ones everybody has.
const industryCosts = <String, List<String>>{
  'hotel': ['Gas', 'Cleaning', 'Garbage collection'],
  'cafe': ['Gas', 'Cleaning', 'Machine repairs'],
  'food': ['Bags and packing', 'Fridge repairs'],
  'bakery': ['Gas', 'Firewood', 'Oven repairs', 'Bags and packing'],
  'sweetshop': ['Fridge repairs', 'Bags and packing'],
  'salon': ['Shampoo, colour and creams', 'Towels and laundry', 'Commission to staff'],
  'clothes': ['Bags and packing', 'Advertising'],
  'shoes': ['Bags and packing', 'Advertising'],
  'tailor': ['Thread, zips and buttons', 'Machine repairs'],
  'laundry': ['Soap and softener', 'Machine repairs', 'Delivery'],
  'phones': ['Tools', 'Advertising'],
  'garage': ['Tools', 'Oil waste removal', 'Insurance'],
  'repairs': ['Tools', 'Small parts'],
  'printshop': ['Ink and toner', 'Paper', 'Machine repairs'],
  'classes': ['Hall rent', 'Printing notes', 'Advertising'],
  'gifts': ['Wrapping', 'Delivery', 'Advertising'],
  'stationery': ['Bags and packing'],
  'homegoods': ['Bags and packing', 'Delivery'],
  'plantshop': ['Fertiliser', 'Pots and bags'],
  'vehicleparts': ['Delivery', 'Advertising'],
  'homeCakes': ['Gas', 'Boxes and boards', 'Delivery', 'Advertising'],
  'homeFood': ['Gas', 'Lunch sheets and boxes', 'Delivery'],
  'homeSewing': ['Machine repairs', 'Delivery', 'Advertising'],
  'home': ['Packing', 'Delivery', 'Advertising'],
  'makeBakery': ['Gas', 'Firewood', 'Oven repairs'],
  'makeFood': ['Gas', 'Machine repairs', 'Health permits'],
  'sweets': ['Gas', 'Health permits'],
  'spices': ['Machine repairs', 'Health permits'],
  'rice': ['Machine repairs', 'Store rent'],
  'pickles': ['Gas', 'Health permits'],
  'dairy': ['Gas', 'Cold room', 'Health permits'],
  'icecream': ['Cold room', 'Freezer repairs', 'Health permits'],
  'drinks': ['Machine repairs', 'Health permits'],
  'water': ['Water testing', 'Filters', 'Machine repairs'],
  'tea': ['Firewood', 'Machine repairs'],
  'coconut': ['Machine repairs', 'Store rent'],
  'catering': ['Gas', 'Plates and spoons', 'Extra helpers'],
  'farm': ['Animal food', 'Medicine and vet', 'Shed repairs'],
  'vegetables': ['Fertiliser', 'Seeds and plants', 'Extra helpers', 'Market fees'],
  'fish': ['Ice', 'Boat or harbour fees', 'Cold room'],
  'meat': ['Ice', 'Cold room', 'Health permits'],
  'plants': ['Fertiliser', 'Pots and bags', 'Extra helpers'],
  'animalfeed': ['Machine repairs', 'Store rent'],
  'makeClothes': ['Machine repairs', 'Piece work pay', 'Thread and needles'],
  'fabric': ['Machine repairs', 'Piece work pay'],
  'shoesbags': ['Machine repairs', 'Piece work pay'],
  'jewellery': ['Tools', 'Insurance', 'Security'],
  'cleaning': ['Safety items', 'Machine repairs'],
  'candles': ['Gas', 'Safety items'],
  'furniture': ['Machine repairs', 'Tools', 'Delivery'],
  'metalwork': ['Welding gas', 'Tools', 'Machine repairs'],
  'building': ['Machine repairs', 'Permits', 'Drivers'],
  'potsplastic': ['Firewood', 'Machine repairs'],
  'beauty': ['Product testing', 'Advertising'],
  'ayurveda': ['Permits', 'Product testing'],
  'packaging': ['Machine repairs', 'Ink'],
  'printing': ['Ink and toner', 'Machine repairs', 'Design software'],
  'books': ['Machine repairs', 'Store rent'],
  'toys': ['Tools', 'Paint'],
  'electrical': ['Store rent', 'Product testing'],
  'parts': ['Store rent', 'Insurance'],
  'chemicals': ['Safety items', 'Permits', 'Store rent'],
  'gas': ['Permits', 'Safety items', 'Insurance'],
  'distributor': ['Store rent', 'Drivers', 'Vehicle insurance'],
  'other': ['Repairs', 'Advertising'],
  'makeOther': ['Machine repairs', 'Store rent'],
};

/// Every line of business Mudalali sets itself up for, in the order it is offered.
const industries = [
  Industry('hotel', BusinessType.restaurant, 'Food and drink', 'Hotel or restaurant', 'Rice and curry, kottu, tea', {BusinessRole.shop, BusinessRole.both}, units: ['each', 'kg'], planDays: 2, items: '''
# Rice & curry
-Rice & curry (veg)|එළවළු බත්
-Rice & curry (fish)|මාළු බත්
-Rice & curry (chicken)|කුකුල් මස් බත්
-Rice & curry (egg)|බිත්තර බත්
-Fried rice|ෆ්‍රයිඩ් රයිස්
# Kottu & roti
-Egg kottu|බිත්තර කොත්තු
-Chicken kottu|චිකන් කොත්තු
-Parata|පරාටා
-Pol roti|පොල් රොටි
-Plain hopper|ආප්ප
-Egg hopper|බිත්තර ආප්ප
-String hoppers|ඉඳිආප්ප
# Short eats
-Fish bun|මාළු පාන්
-Vegetable roti|එළවළු රොටි
-Chicken roll|චිකන් රෝල්
-Vadai|වඩේ
# Drinks
-Plain tea|ප්ලේන්ටි
-Milk tea|කිරි තේ
-Coffee|කෝපි
Water bottle|වතුර බෝතලය
Soft drink (bottle)|බීම බෝතලය'''),
  Industry('cafe', BusinessType.restaurant, 'Food and drink', 'Café or juice bar', 'Coffee, juice, short eats', {BusinessRole.shop, BusinessRole.both}, units: ['each', 'kg'], on: {'menuGrid'}, planDays: 2, items: '''
# Hot drinks
-Milk coffee|කිරි කෝපි
-Black coffee|කළු කෝපි
-Milk tea|කිරි තේ
-Hot chocolate|හොට් චොකලට්
# Cold drinks
-Mango juice|අඹ ජූස්
-Papaya juice|පැපොල් ජූස්
-Lime juice|දෙහි බීම
-Avocado juice|අලිගැටපේර ජූස්
-Faluda|ෆලූඩා
-Iced coffee|අයිස් කෝපි
# To eat
-Sandwich|සැන්විච්
Fish bun|මාළු පාන්
Chicken roll|චිකන් රෝල්
Chocolate cake (piece)|චොකලට් කේක් කෑල්ල'''),
  Industry('food', BusinessType.grocery, 'Food and drink', 'Food shop', 'Eggs, chicken, vegetables', {BusinessRole.shop, BusinessRole.both}, units: ['each', 'kg', 'pack'], details: [bestBefore], freshDays: 3, planDays: 3, items: '''
# Eggs, meat & fish
Eggs|බිත්තර
Chicken|කුකුල් මස්|kg
Fish|මාළු|kg
Dried fish|කරවල|kg
Sausages (packet)|සොසේජස්
# Vegetables & fruit
Big onions|ලොකු ලූනු|kg
Potatoes|අල|kg
Tomatoes|තක්කාලි|kg
Carrots|කැරට්|kg
Bananas|කෙසෙල්|kg
Papaya|පැපොල්|kg
Coconut|පොල්
# Every day
Bread|පාන්
Milk (packet)|කිරි
Rice|හාල්|kg
Sugar|සීනි|kg
Dhal|පරිප්පු|kg
Water bottle|වතුර බෝතලය
Soft drink (bottle)|බීම බෝතලය'''),
  Industry('bakery', BusinessType.retail, 'Food and drink', 'Bakery', 'Bread, buns, cakes', _shop, units: ['each', 'kg', 'pack'], details: [bestBefore], bill: [_bMessage, _bReady], on: {'menuGrid', 'localNames'}, freshDays: 1, low: 5, planDays: 1, items: '''
# Bread
Bread loaf|පාන් ගෙඩිය
Roast paan|රෝස් පාන්
Kimbula bun|කිඹුලා බනිස්
Tea bun|තේ බනිස්
# Short eats
Fish bun|මාළු පාන්
Egg roll|බිත්තර රෝල්
Patties|පැටිස්
Sausage bun|සොසේජස් බනිස්
# Cakes
Butter cake (1 kg)|බටර් කේක්
Cup cake|කප් කේක්
-Birthday cake|උපන්දින කේක්'''),
  Industry('sweetshop', BusinessType.retail, 'Food and drink', 'Sweets and ice cream', 'Sweets, chocolates, ice cream', _shop, units: ['each', 'kg', 'pack'], details: [_flavour, bestBefore], on: {'menuGrid'}, freshDays: 14, planDays: 3, items: '''
# Sweets
Kokis|කොකිස්|pack
Kavum|කැවුම්
Milk toffee|මිල්ක් ටොෆි|pack
Boondi|බූන්දි|kg
Chocolate bar|චොකලට්
# Ice cream
Ice cream cone|අයිස් ක්‍රීම් කෝන්
Ice cream cup|අයිස් ක්‍රීම් කප්
Ice cream tub (1 L)|අයිස් ක්‍රීම් 1 L'''),
  Industry('salon', BusinessType.services, 'Beauty and clothes', 'Salon', 'Hair, beauty, bridal', _shop, details: [_time], bill: [_bBy], items: '''
# Hair
-Haircut (men)|කොණ්ඩය කැපීම (පිරිමි)
-Haircut (ladies)|කොණ්ඩය කැපීම (කාන්තා)
-Haircut (child)|කොණ්ඩය කැපීම (ළමා)
-Beard trim|රැවුල කැපීම
-Shave|රැවුල බෑම
-Hair wash|කොණ්ඩය සේදීම
-Hair colour|කොණ්ඩයට පාට කිරීම
-Hair straightening|කොණ්ඩය කෙළින් කිරීම
# Beauty
-Facial|ෆේෂල්
-Cleanup|ක්ලීන්අප්
-Threading|ත්‍රෙඩින්
-Waxing|වැක්සින්
-Manicure|මැනිකියුර්
-Pedicure|පෙඩිකියුර්
-Party make-up|පාටි මේකප්
-Bridal dressing|මනාලියන් සැරසීම'''),
  Industry('clothes', BusinessType.retail, 'Beauty and clothes', 'Clothes', 'Dresses, sarees, shirts', _shop, word: 'Clothes', units: ['each', 'set', 'm'], details: [_size, _colour, _material], low: 2, planDays: 30, items: '''
# Ladies
Frock|ගවුම
Saree|සාරිය
Blouse|බ්ලවුස්
Skirt|සාය
# Gents
Shirt|කමිසය
T-shirt|ටී ෂර්ට්
Trouser|කලිසම
Sarong|සරම
# Children
Baby suit|බේබි සූට්|set
School uniform|පාසල් නිල ඇඳුම|set'''),
  Industry('shoes', BusinessType.retail, 'Beauty and clothes', 'Shoes and bags', 'Slippers, shoes, handbags', _shop, units: ['pair', 'each'], details: [_shoeSize, _colour, _brand], low: 2, planDays: 30, items: '''
# Shoes
Slippers|සෙරෙප්පු|pair
Sandals|සැන්ඩල්|pair
School shoes|පාසල් සපත්තු|pair
Office shoes|කාර්යාල සපත්තු|pair
Socks|මේස්|pair
# Bags
Handbag|අත් බෑගය
School bag|පාසල් බෑගය
Purse|පසුම්බිය'''),
  Industry('tailor', BusinessType.services, 'Beauty and clothes', 'Tailor', 'Sewing and fixing clothes', _shop, bill: [_bMeasure, _bReady], on: {'orders'}, items: '''
# Sewing
-Blouse sewing|බ්ලවුස් මැසීම
-Frock sewing|ගවුම් මැසීම
-Trouser sewing|කලිසම් මැසීම
-Shirt sewing|කමිස මැසීම
-Curtain sewing|තිර රෙදි මැසීම
# Fixing
-Shorten trouser|කලිසම කොට කිරීම
-Change zip|සිප් එක මාරු කිරීම
-Take in or let out|ඇඳුම හදා දීම'''),
  Industry('laundry', BusinessType.services, 'Beauty and clothes', 'Laundry', 'Washing, ironing, dry cleaning', _shop, units: ['each', 'kg'], bill: [_bPieces, _bReady], on: {'orders'}, items: '''
# Washing
-Wash and iron|සේදීම සහ මැදීම|kg
-Wash only|සේදීම|kg
-Iron only|මැදීම
# Dry cleaning
-Saree|සාරිය
-Suit|සූට් එක
-Bed sheet|ඇඳ ඇතිරිල්ල
-Curtain|තිර රෙදි'''),
  Industry('phones', BusinessType.retail, 'Phones, repairs and work', 'Phones and electronics', 'Phones, covers, chargers', _shop, details: [_brand, _model, _colour, _warranty, _serial], bill: [_bImei], low: 2, planDays: 30, items: '''
# Phones
Smart phone|ස්මාර්ට් ෆෝන්
Button phone|බොත්තම් ෆෝන්
# Accessories
Phone cover|ෆෝන් කවරය
Tempered glass|ටෙම්පර් ග්ලාස්
Charger|චාජරය
Charging cable|චාජ් වයරය
Earphones|ඉයර් ෆෝන්
Power bank|පවර් බෑන්ක්
Memory card|මෙමරි කාඩ්
# Services
-Reload|රීලෝඩ්
-Screen change|ඩිස්ප්ලේ මාරු කිරීම'''),
  Industry('garage', BusinessType.services, 'Phones, repairs and work', 'Garage', 'Vehicle repair and service', _shop, units: ['each', 'set', 'L'], bill: [_bVehicle, _bKm, _bProblem, _bReady], on: {'stock', 'orders'}, low: 3, planDays: 14, items: '''
# Work
-Full service|සම්පූර්ණ සර්විස්
-Oil change|ඔයිල් මාරු කිරීම
-Brake repair|බ්‍රේක් හැදීම
-Tyre change|ටයර් මාරු කිරීම
-Wash|වාහනය සේදීම
-Labour|වැඩ කුලිය
# Parts
Engine oil (1 L)|එන්ජින් ඔයිල්
Oil filter|ඔයිල් ෆිල්ටර්
Brake pads|බ්‍රේක් පෑඩ්|set
Spark plug|ස්පාර්ක් ප්ලග්
Bulb|බල්බ්'''),
  Industry('repairs', BusinessType.services, 'Phones, repairs and work', 'Repair shop', 'Phones, TVs, fans, watches', _shop, bill: [_bItem, _bProblem, _bReady], on: {'stock', 'orders'}, low: 2, planDays: 14, items: '''
# Work
-Check and find the problem|දෝෂය බැලීම
-Phone repair|ෆෝන් හැදීම
-TV repair|TV හැදීම
-Fan repair|ෆෑන් හැදීම
-Watch battery|ඔරලෝසු බැටරි
-Labour|වැඩ කුලිය
# Parts
Phone display|ෆෝන් ඩිස්ප්ලේ
Phone battery|ෆෝන් බැටරි
Capacitor|කැපෑසිටර්'''),
  Industry('printshop', BusinessType.services, 'Phones, repairs and work', 'Photocopy and printing', 'Copies, prints, photos', _shop, units: ['each', 'set'], bill: [_bDesign, _bReady], on: {'stock', 'menuGrid'}, low: 5, items: '''
# Copies and prints
-Photocopy (A4)|ෆොටෝ කොපි
-Black print (A4)|කළු සුදු ප්‍රින්ට්
-Colour print (A4)|කලර් ප්‍රින්ට්
-Scan|ස්කෑන්
-Laminate|ලැමිනේට්
-Binding|බයින්ඩින්
-ID photos|හැඳුනුම්පත් ඡායාරූප|set
# To sell
Pen|පෑන
Exercise book|අභ්‍යාස පොත
File cover|ෆයිල් කවරය'''),
  Industry('classes', BusinessType.services, 'Phones, repairs and work', 'Classes and lessons', 'Tuition, music, driving', _shop, word: 'Classes', units: ['month', 'class', 'hour', 'each'], bill: [_bStudent, _bMonth], off: {'stock'}, items: '''
# Classes
-Monthly class fee|මාසික පන්ති ගාස්තුව|month
-One class|එක පන්තියක්|class
-Private lesson|පෞද්ගලික පන්තිය|hour
-Joining fee|ඇතුළත් වීමේ ගාස්තුව|each
-Notes|නිබන්ධන|each'''),
  Industry('gifts', BusinessType.retail, 'Home, gifts and more', 'Flowers and gifts', 'Flowers, cards, toys', _shop, units: ['each', 'bunch', 'set'], details: [_colour], bill: [_bAddress, _bReady], low: 3, items: '''
# Flowers
-Rose bouquet|රෝස මල් කළඹ|bunch
-Mixed bouquet|මිශ්‍ර මල් කළඹ|bunch
Single rose|රෝස මලක්
-Wreath|මල් වඩම
# Gifts
Greeting card|සුබ පැතුම් පත
Teddy bear|ටෙඩි බෙයාර්
Gift box|තෑගි පෙට්ටිය
Mug|මග් එක'''),
  Industry('stationery', BusinessType.retail, 'Home, gifts and more', 'Books and stationery', 'Books, pens, school things', _shop, units: ['each', 'pack', 'box'], details: [_pages, _brand], low: 5, planDays: 14, items: '''
# Books
Exercise book|අභ්‍යාස පොත
Drawing book|චිත්‍ර පොත
CR book|CR පොත
# To write
Pen|පෑන
Pencil|පැන්සල
Eraser|මකනය
Colour pencils|පාට පැන්සල්|box
A4 paper|A4 කොළ|pack'''),
  Industry('homegoods', BusinessType.retail, 'Home, gifts and more', 'Things for the home', 'Pots, plastic, electric goods', _shop, units: ['each', 'set'], details: [_brand, _warranty, _colour], low: 2, planDays: 30, items: '''
# Kitchen
Saucepan|සාස්පාන
Rice cooker|රයිස් කුකර්
Plate|පිඟාන
Water jug|වතුර ජෝගුව
# Home
Plastic chair|ප්ලාස්ටික් පුටුව
Bucket|බාල්දිය
Broom|ඉදල
LED bulb|LED බල්බ්'''),
  Industry('plantshop', BusinessType.retail, 'Home, gifts and more', 'Plants', 'Flower plants, pots, soil', _shop, word: 'Plants', units: ['each', 'bag'], details: [_size, _colour], low: 3, items: '''
# Plants
Rose plant|රෝස පැළය
Orchid|ඕකිඩ්
Anthurium|ඇන්තූරියම්
Coconut plant|පොල් පැළය
Mango plant|අඹ පැළය
# For the garden
Pot|මල් පෝච්චිය
Soil mix|පස් මිශ්‍රණය|bag
Fertiliser|පොහොර|bag'''),
  Industry('vehicleparts', BusinessType.retail, 'Home, gifts and more', 'Vehicle parts', 'Bike, three wheeler and car parts', _shop, units: ['each', 'set', 'L'], details: [_brand, _fits, _warranty], low: 2, planDays: 30, items: '''
# Parts
Brake pads|බ්‍රේක් පෑඩ්|set
Spark plug|ස්පාර්ක් ප්ලග්
Tube|ටියුබ්
Tyre|ටයර්
Side mirror|සයිඩ් මිරර්
Battery|බැටරි
# Oil
Engine oil|එන්ජින් ඔයිල්|L'''),
  Industry('other', BusinessType.retail, 'Home, gifts and more', 'Something else', 'Any other shop or work', _shop, units: ['each', 'kg', 'L', 'm', 'pack', 'box', 'set', 'hour']),
  Industry('homeCakes', BusinessType.home, 'Work from home', 'Cakes at home', 'Birthday cakes, cup cakes', _shop, word: 'Cakes', units: ['each', 'kg', 'box'], details: [_flavour, _weight], bill: [_bMessage], low: 2, items: '''
# Cakes
-Birthday cake (1 kg)|උපන්දින කේක් 1 kg
-Birthday cake (2 kg)|උපන්දින කේක් 2 kg
-Wedding cake|විවාහ කේක්
-Butter cake|බටර් කේක්|kg
-Chocolate cake|චොකලට් කේක්|kg
# Small things
-Cup cakes (box of 12)|කප් කේක් 12|box
-Brownies|බ්‍රවුනි|box
-Cookies|කුකීස්|box
~Flour|පිටි|kg
~Sugar|සීනි|kg
~Butter|බටර්|kg
~Eggs|බිත්තර
~Cake box|කේක් පෙට්ටිය'''),
  Industry('homeFood', BusinessType.home, 'Work from home', 'Food from home', 'Lunch packets, string hoppers', _shop, units: ['each', 'pack', 'kg'], bill: [_bPeople, _bSite], items: '''
# Meals
-Lunch packet (veg)|එළවළු බත් පැකට්
-Lunch packet (chicken)|චිකන් බත් පැකට්
-String hoppers|ඉඳිආප්ප|pack
-Pittu|පිට්ටු
-Milk rice|කිරිබත්|kg
# Extra
-Pol sambol|පොල් සම්බෝල
-Chicken curry|චිකන් කරි|kg
~Rice|හාල්|kg
~Coconut|පොල්
~Chicken|කුකුල් මස්|kg'''),
  Industry('homeSewing', BusinessType.home, 'Work from home', 'Sewing at home', 'Frocks, blouses, curtains', _shop, units: ['each', 'set', 'm'], details: [_size, _colour, _material], bill: [_bMeasure], items: '''
# Sewing
-Frock|ගවුම
-Saree blouse|සාරි හැට්ටය
-Baby clothes|බබාගේ ඇඳුම්|set
-Curtains|තිර රෙදි|m
-Cushion cover|කුෂන් කවරය
~Fabric|රෙදි|m
~Thread|නූල්
~Zip|සිප්
~Buttons|බොත්තම්'''),
  Industry('home', BusinessType.home, 'Work from home', 'Home business', 'Crafts, soap, candles, anything', _shop, units: ['each', 'set', 'pack', 'kg'], details: [_colour, _measure], low: 3, items: '''
# Crafts
Handmade card|අතින් හැදූ කාඩ්
Candle|ඉටිපන්දම
Handmade soap|අතින් හැදූ සබන්
Crochet toy|ක්‍රොෂේ සෙල්ලම් බඩු
Wall hanging|බිත්ති සැරසිලි
~Wax|ඉටි|kg
~Wool|ලොම් නූල්
~Gift box|තෑගි පෙට්ටිය'''),
  Industry('makeBakery', BusinessType.manufacturer, 'Food', 'Bakery products', 'Bread, buns, cakes', _supply, units: ['each', 'pack', 'kg'], details: [bestBefore, _batch], bill: [_bCrates, _bLorry], freshDays: 1, planDays: 2, items: '''
# Bread and buns
Bread loaf|පාන් ගෙඩිය
Sandwich bread|සැන්විච් පාන්|pack
Kimbula bun|කිඹුලා බනිස්
Tea bun|තේ බනිස්
Fish bun|මාළු පාන්
# Cakes
Butter cake (packet)|බටර් කේක් පැකට්|pack
Cup cakes|කප් කේක්|pack
Rusks|රස්ක්|pack
~Flour|පිටි|kg
~Sugar|සීනි|kg
~Yeast|යීස්ට්|kg
~Margarine|මාගරින්|kg
~Bread bags|පාන් බෑග්'''),
  Industry('makeFood', BusinessType.manufacturer, 'Food', 'Short eats and snacks', 'Rolls, murukku, chips', _supply, units: ['each', 'pack', 'kg'], details: [_weight, bestBefore], bill: [_bCrates], freshDays: 5, items: '''
# Short eats
Fish roll|මාළු රෝල්
Patties|පැටිස්
Cutlet|කට්ලට්
Samosa|සමෝසා
# Snacks in packets
Murukku|මුරුක්කු|pack
Cassava chips|මඤ්ඤොක්කා චිප්ස්|pack
Bite mixture|බයිට් මික්ස්|pack
Fried peanuts|බැදපු රටකජු|pack
~Flour|පිටි|kg
~Cooking oil|තෙල්|L
~Packets|පැකට් කවර
~Labels|ලේබල්'''),
  Industry('sweets', BusinessType.manufacturer, 'Food', 'Sweets and chocolates', 'Kokis, toffee, dodol, jaggery', _supply, units: ['pack', 'each', 'kg', 'box'], details: [_flavour, _weight, bestBefore], freshDays: 14, items: '''
# Sweets
Kokis|කොකිස්|pack
Kavum|කැවුම්|pack
Aluwa|අළුවා|pack
Milk toffee|මිල්ක් ටොෆි|pack
Kalu dodol|කළු දොදොල්|kg
Jaggery|හකුරු|kg
Sesame balls|තල ගුලි|pack
Chocolates|චොකලට්|box
~Sugar|සීනි|kg
~Milk powder|කිරි පිටි|kg
~Packets|පැකට් කවර'''),
  Industry('spices', BusinessType.manufacturer, 'Food', 'Spices', 'Chilli, curry powder, cinnamon', _supply, units: ['pack', 'kg', 'g'], details: [_weight, bestBefore, _batch], freshDays: 30, planDays: 14, items: '''
# Powders
Chilli powder|මිරිස් කුඩු|pack
Curry powder|තුනපහ කුඩු|pack
Turmeric powder|කහ කුඩු|pack
Pepper powder|ගම්මිරිස් කුඩු|pack
Chilli flakes|කෑලි මිරිස්|pack
# Whole
Cinnamon|කුරුඳු|kg
Pepper|ගම්මිරිස්|kg
Cardamom|එනසාල්|kg
Cloves|කරාබු නැටි|kg
~Dried chilli|වියළි මිරිස්|kg
~Coriander|කොත්තමල්ලි|kg
~Packets|පැකට් කවර'''),
  Industry('rice', BusinessType.manufacturer, 'Food', 'Rice and flour', 'Samba, nadu, rice flour', _supply, units: ['kg', 'bag', 'pack'], details: [_weight, _batch], bill: [_bLorry, _bDriver], low: 50, planDays: 14, items: '''
# Rice
Samba|සම්බා|kg
Keeri samba|කීරි සම්බා|kg
Nadu|නාඩු|kg
Red rice|රතු හාල්|kg
Samba (25 kg bag)|සම්බා 25 kg මල්ල|bag
# Flour
Rice flour|හාල් පිටි|pack
Kurakkan flour|කුරක්කන් පිටි|pack
String hopper flour|ඉඳිආප්ප පිටි|pack
~Paddy|වී|kg
~Rice bags|හාල් මලු'''),
  Industry('pickles', BusinessType.manufacturer, 'Food', 'Jams, sauces and pickles', 'Bottled and packed food', _supply, units: ['bottle', 'pack', 'box'], details: [_weight, _flavour, bestBefore, _batch], freshDays: 30, planDays: 14, items: '''
# Bottles
Chutney|චට්නි|bottle
Lime pickle|ලුණු දෙහි|bottle
Mixed fruit jam|මික්ස් ෆෘට් ජෑම්|bottle
Chilli paste|චිලි පේස්ට්|bottle
Tomato sauce|තක්කාලි සෝස්|bottle
Bee honey|මී පැණි|bottle
Treacle|පැණි|bottle
~Bottles|බෝතල්
~Lids|මූඩි
~Labels|ලේබල්
~Sugar|සීනි|kg'''),
  Industry('dairy', BusinessType.manufacturer, 'Food', 'Milk, curd and yoghurt', 'Fresh things kept cold', _supply, units: ['each', 'L', 'pot', 'box'], details: [_flavour, bestBefore, _batch], bill: [_bCrates, _bLorry], freshDays: 2, planDays: 2, items: '''
# Milk
Fresh milk|නැවුම් කිරි|L
Flavoured milk|රසකළ කිරි
# Curd and yoghurt
Curd (1 L pot)|මී කිරි|pot
Yoghurt cup|යෝගට්
Drinking yoghurt|බොන යෝගට්
Ghee|ගිතෙල්
Butter|බටර්
~Raw milk|අමු කිරි|L
~Yoghurt cups|යෝගට් කෝප්ප
~Clay pots|මැටි හට්ටි'''),
  Industry('icecream', BusinessType.manufacturer, 'Food', 'Ice cream and frozen food', 'Ice cream, ice packets, sausages', _supply, units: ['each', 'L', 'box', 'pack'], details: [_flavour, bestBefore], bill: [_bLorry], freshDays: 14, planDays: 3, items: '''
# Ice cream
Ice cream cup|අයිස් ක්‍රීම් කප්
Ice cream cone|අයිස් ක්‍රීම් කෝන්
Ice cream tub (1 L)|අයිස් ක්‍රීම් 1 L
Ice packets|අයිස් පැකට්
# Frozen
Sausages|සොසේජස්|pack
Meat balls|මීට් බෝල්ස්|pack
Frozen parata|ෆ්‍රෝසන් පරාටා|pack
Ice cubes|අයිස් කැට|pack
~Milk powder|කිරි පිටි|kg
~Sugar|සීනි|kg
~Cups|කෝප්ප'''),
  Industry('drinks', BusinessType.manufacturer, 'Food', 'Drinks', 'Juice, soft drinks, king coconut', _supply, units: ['bottle', 'box', 'each', 'L'], details: [_flavour, _weight, bestBefore], bill: [_bCans, _bLorry], freshDays: 14, planDays: 5, items: '''
# Bottles
Mango drink|අඹ බීම|bottle
Orange drink|දොඩම් බීම|bottle
Ginger beer|ඉඟුරු බීම|bottle
Soda|සෝඩා|bottle
Nelli drink|නෙල්ලි බීම|bottle
# Fresh
King coconut|තැඹිලි
Cordial|කෝඩියල්|bottle
~Bottles|බෝතල්
~Lids|මූඩි
~Sugar|සීනි|kg'''),
  Industry('water', BusinessType.manufacturer, 'Food', 'Drinking water', 'Bottles and 19 litre cans', _supply, units: ['bottle', 'can', 'box'], details: [_weight], bill: [_bCans, _bLorry], planDays: 3, items: '''
# Water
Water bottle 500 ml|වතුර බෝතලය 500 ml|bottle
Water bottle 1 L|වතුර බෝතලය 1 L|bottle
Water bottle 5 L|වතුර බෝතලය 5 L|bottle
Water can 19 L|වතුර කෑන් 19 L|can
Box of 500 ml (24)|500 ml පෙට්ටිය|box
~Empty bottles|හිස් බෝතල්
~Lids|මූඩි
~Labels|ලේබල්'''),
  Industry('tea', BusinessType.manufacturer, 'Food', 'Tea and coffee', 'Tea leaves, dust, coffee powder', _supply, units: ['kg', 'pack', 'box'], details: [_grade, _weight, bestBefore], freshDays: 60, low: 10, planDays: 14, items: '''
# Tea
BOPF tea|BOPF තේ|kg
Tea dust|තේ කුඩු|kg
Tea packet|තේ පැකට්|pack
Tea bags|තේ බෑග්|box
Green tea|ග්‍රීන් ටී|pack
# Coffee
Coffee powder|කෝපි කුඩු|pack
Coffee beans|කෝපි ඇට|kg
~Tea leaves|තේ දළු|kg
~Packets|පැකට් කවර'''),
  Industry('coconut', BusinessType.manufacturer, 'Food', 'Coconut and oil', 'Coconut oil, coconuts, coir', _supply, units: ['each', 'L', 'kg', 'bottle'], details: [_grade, bestBefore], bill: [_bLorry], freshDays: 30, low: 20, items: '''
# Coconut
Coconut|පොල්
Coconut oil|පොල් තෙල්|L
Coconut oil bottle|පොල් තෙල් බෝතලය|bottle
Scraped coconut|ගාපු පොල්|kg
Copra|කොප්පරා|kg
Coconut milk|පොල් කිරි|L
Coir rope|කොහු ලණු|kg
~Coconuts|පොල්
~Bottles|බෝතල්'''),
  Industry('catering', BusinessType.manufacturer, 'Food', 'Meals and catering', 'Lunch packets, functions', _supply, units: ['each', 'pack', 'kg'], bill: [_bEvent, _bPeople, _bSite], off: {'stock'}, items: '''
# Packets
-Lunch packet (veg)|එළවළු බත් පැකට්
-Lunch packet (fish)|මාළු බත් පැකට්
-Lunch packet (chicken)|චිකන් බත් පැකට්
-Breakfast packet|උදේ කෑම පැකට්
# For events
-Buffet for one person|බුෆේ (එක් අයෙකුට)
-Short eats for one person|ෂෝට් ඊට්ස් (එක් අයෙකුට)
-Tea for one person|තේ (එක් අයෙකුට)
~Rice|හාල්|kg
~Chicken|කුකුල් මස්|kg
~Vegetables|එළවළු|kg
~Lunch sheets|ලන්ච් ෂීට්'''),
  Industry('farm', BusinessType.manufacturer, 'Farm and sea', 'Eggs and chicken', 'From your farm to shops', _supply, units: ['each', 'tray', 'kg'], details: [_grade, bestBefore], bill: [_bCrates, _bLorry], freshDays: 5, low: 30, planDays: 3, items: '''
# Eggs
Brown eggs|රතු බිත්තර
White eggs|සුදු බිත්තර
Egg tray (30)|බිත්තර තැටිය 30|tray
# Chicken
Whole chicken|සම්පූර්ණ කුකුල් මස්|kg
Chicken pieces|කුකුල් මස් කෑලි|kg
Live chicken|පණ පිටින් කුකුළන්|kg
~Chicken food|කුකුල් කෑම|kg
~Egg trays|බිත්තර තැටි'''),
  Industry('vegetables', BusinessType.manufacturer, 'Farm and sea', 'Vegetables and fruit', 'Fresh from the farm', _supply, units: ['kg', 'each', 'bunch'], details: [_grade, _caught], bill: [_bLorry, _bCrates], low: 20, planDays: 2, items: '''
# Vegetables
Carrot|කැරට්|kg
Beans|බෝංචි|kg
Cabbage|ගෝවා|kg
Pumpkin|වට්ටක්කා|kg
Brinjal|වම්බටු|kg
Leaves (gotukola)|ගොටුකොළ|bunch
# Fruit
Banana|කෙසෙල්|kg
Papaya|පැපොල්|kg
Pineapple|අන්නාසි
Mango|අඹ|kg'''),
  Industry('fish', BusinessType.manufacturer, 'Farm and sea', 'Fish and dried fish', 'Fresh fish, prawns, dried fish', _supply, units: ['kg', 'each', 'pack'], details: [_caught, bestBefore], bill: [_bLorry], freshDays: 1, low: 10, planDays: 1, items: '''
# Fresh
Thalapath|තලපත්|kg
Kelawalla|කෙලවල්ලා|kg
Balaya|බලයා|kg
Salaya|සාලයා|kg
Prawns|ඉස්සෝ|kg
Cuttlefish|දැල්ලෝ|kg
# Dried
Dried sprats|හාල්මැස්සෝ|kg
Dried fish (katta)|කට්ට කරවල|kg
Maldive fish|උම්බලකඩ|kg'''),
  Industry('meat', BusinessType.manufacturer, 'Farm and sea', 'Meat', 'Beef, pork, mutton', _supply, units: ['kg', 'pack'], details: [bestBefore, _batch], bill: [_bLorry], freshDays: 1, low: 10, planDays: 2, items: '''
# Meat
Beef|හරක් මස්|kg
Pork|ඌරු මස්|kg
Mutton|එළු මස්|kg
Minced meat|අඹරපු මස්|pack
Bones|ඇට|kg'''),
  Industry('plants', BusinessType.manufacturer, 'Farm and sea', 'Plants and flowers', 'Nursery plants, cut flowers', _supply, word: 'Plants', units: ['each', 'bunch', 'tray'], details: [_size, _colour], bill: [_bLorry], low: 10, items: '''
# Plants
Rose plant|රෝස පැළය
Anthurium|ඇන්තූරියම්
Coconut plant|පොල් පැළය
Vegetable plants (tray)|එළවළු පැළ තැටිය|tray
# Flowers
Roses|රෝස මල්|bunch
Lotus|නෙළුම් මල්
~Pots|පෝච්චි
~Soil|පස්|kg
~Fertiliser|පොහොර|kg'''),
  Industry('animalfeed', BusinessType.manufacturer, 'Farm and sea', 'Animal food', 'For chicken, cows, dogs, fish', _supply, units: ['kg', 'bag', 'pack'], details: [_weight, bestBefore, _batch], freshDays: 30, low: 20, planDays: 14, items: '''
# Farm
Chicken food|කුකුල් කෑම|kg
Cow food|හරක් කෑම|kg
Poonac|පුන්නක්කු|kg
# Pets
Dog food|බලු කෑම|pack
Fish food|මාළු කෑම|pack
Bird seed|කුරුළු කෑම|kg
~Maize|බඩ ඉරිඟු|kg
~Bags|මලු'''),
  Industry('makeClothes', BusinessType.manufacturer, 'Clothes and fashion', 'Clothes', 'Garments, uniforms, T-shirts', _supply, word: 'Clothes', units: ['each', 'dozen', 'set'], details: [_size, _colour, _material], bill: [_bPo, _bDesign], low: 12, planDays: 30, items: '''
# Clothes
T-shirt|ටී ෂර්ට්
Shirt|කමිසය
Frock|ගවුම
Trouser|කලිසම
Sarong|සරම
Underwear|යට ඇඳුම්|dozen
# Uniforms
School uniform|පාසල් නිල ඇඳුම|set
Work uniform|වැඩ නිල ඇඳුම|set
~Fabric|රෙදි|m
~Thread|නූල්
~Buttons|බොත්තම්
~Labels|ලේබල්'''),
  Industry('fabric', BusinessType.manufacturer, 'Clothes and fashion', 'Fabric and batik', 'Cloth, batik, handloom', _supply, units: ['m', 'each', 'roll'], details: [_colour, _material, _measure], low: 10, planDays: 30, items: '''
# By metre
Cotton fabric|කපු රෙදි|m
Batik fabric|බතික් රෙදි|m
Handloom fabric|අත් යන්ත්‍ර රෙදි|m
Curtain fabric|තිර රෙදි|m
# Ready
Batik sarong|බතික් සරම
Batik saree|බතික් සාරිය
Handloom saree|අත් යන්ත්‍ර සාරිය
~Dye|සායම්|kg
~Plain cloth|සුදු රෙදි|m
~Wax|ඉටි|kg'''),
  Industry('shoesbags', BusinessType.manufacturer, 'Clothes and fashion', 'Shoes and bags', 'Slippers, shoes, school bags', _supply, units: ['pair', 'each', 'dozen'], details: [_shoeSize, _colour, _material], bill: [_bPo], low: 12, planDays: 30, items: '''
# Shoes
Slippers|සෙරෙප්පු|pair
Sandals|සැන්ඩල්|pair
School shoes|පාසල් සපත්තු|pair
# Bags
School bag|පාසල් බෑගය
Handbag|අත් බෑගය
Cloth bag|රෙදි බෑගය
~Rubber sheet|රබර් ෂීට්
~Leather|සම්|m
~Glue|ගම්|L'''),
  Industry('jewellery', BusinessType.manufacturer, 'Clothes and fashion', 'Jewellery', 'Gold, silver, fancy', _supply, units: ['each', 'pair', 'set', 'g'], details: [_karat, _size, _serial], bill: [_bDesign, _bReady], low: 2, planDays: 30, items: '''
# Jewellery
Ring|මුද්ද
Chain|මාලය
Earrings|කරාබු|pair
Bangle|වළල්ල
Bracelet|අත් මාලය
Wedding set|විවාහ කට්ටලය|set
~Gold|රන්|g
~Silver|රිදී|g
~Stones|ගල්'''),
  Industry('cleaning', BusinessType.manufacturer, 'Home and building', 'Soap and cleaning', 'Soap, washing powder, brooms', _supply, units: ['each', 'bottle', 'pack', 'L', 'box'], details: [_weight, _batch], low: 20, planDays: 14, items: '''
# Soap and liquids
Washing soap|රෙදි සබන්
Hand wash|අත් සෝදන දියර|bottle
Dish wash|පිඟන් සෝදන දියර|bottle
Washing powder|සේදුම් කුඩු|pack
Floor cleaner|බිම පිරිසිදු කරන දියර|bottle
# To clean
Broom|ඉදල
Ekel broom|ඉරටු ඉදල
Mop|මොප් එක
~Bottles|බෝතල්
~Labels|ලේබල්'''),
  Industry('candles', BusinessType.manufacturer, 'Home and building', 'Candles and incense', 'Candles, joss sticks, oil lamps', _supply, units: ['pack', 'box', 'each'], details: [_weight, _colour], low: 20, planDays: 14, items: '''
# To light
Candles|ඉටිපන්දම්|pack
Joss sticks|හඳුන්කූරු|pack
Incense powder|සුවඳ කුඩු|pack
Camphor|කපුරු|pack
Clay lamp|මැටි පහන
Wicks|පහන් තිර|pack
~Wax|ඉටි|kg
~Bamboo sticks|බට කූරු|kg
~Packets|පැකට් කවර'''),
  Industry('furniture', BusinessType.manufacturer, 'Home and building', 'Furniture', 'Beds, tables, cupboards', _supply, units: ['each', 'set'], details: [_material, _measure, _colour, _warranty], bill: [_bDesign, _bSite, _bReady], low: 1, planDays: 30, items: '''
# Bedroom
Bed|ඇඳ
Cupboard|අල්මාරිය
Dressing table|කණ්ණාඩි මේසය
# Sitting and dining
Sofa set|සෝෆා කට්ටලය|set
Dining table|කෑම මේසය
Chair|පුටුව
Office table|කාර්යාල මේසය
~Wood|ලී|sq ft
~Nails|ඇණ|kg
~Varnish|වාර්නිෂ්|L'''),
  Industry('metalwork', BusinessType.manufacturer, 'Home and building', 'Doors, gates and windows', 'Wood, steel and aluminium work', _supply, units: ['each', 'sq ft'], details: [_material, _measure, _colour], bill: [_bSite, _bMeasure, _bReady], off: {'stock'}, items: '''
# Made to order
-Gate|ගේට්ටුව|sq ft
-Door|දොර
-Window|ජනේලය|sq ft
-Grill|ග්‍රිල්|sq ft
-Steel roof|යකඩ වහලය|sq ft
-Fixing charge|සවි කිරීමේ ගාස්තුව
~Steel bars|යකඩ කූරු
~Aluminium|ඇලුමිනියම්|m
~Glass|වීදුරු|sq ft
~Paint|පින්තාරු|L'''),
  Industry('building', BusinessType.manufacturer, 'Home and building', 'Bricks, sand and cement', 'Blocks, bricks, sand, metal', _supply, units: ['each', 'cube', 'bag', 'load'], details: [_measure, _grade], bill: [_bSite, _bLorry, _bDriver], low: 100, items: '''
# Bricks and blocks
Bricks|ගඩොල්
Cement block 4 inch|සිමෙන්ති බ්ලොක් 4"
Cement block 6 inch|සිමෙන්ති බ්ලොක් 6"
Interlock paving|ඉන්ටර්ලොක් ගල්
# Loads
River sand|ගං වැලි|cube
Metal 3/4|මෙටල් 3/4|cube
Gravel|බොරළු|cube
Cement|සිමෙන්ති|bag
~Cement|සිමෙන්ති|bag
~Quarry dust|ගල් කුඩු|cube'''),
  Industry('potsplastic', BusinessType.manufacturer, 'Home and building', 'Pots, plastic and kitchen', 'Clay pots, buckets, spoons', _supply, units: ['each', 'set', 'dozen'], details: [_size, _colour], low: 12, planDays: 14, items: '''
# Clay
Clay pot|මැටි වළඳ
Water pot|වතුර කළය
Flower pot|මල් පෝච්චිය
# Plastic and metal
Bucket|බාල්දිය
Basin|බේසම
Plastic chair|ප්ලාස්ටික් පුටුව
Coconut shell spoon|පොල්කටු හැන්ද
~Clay|මැටි|kg
~Plastic|ප්ලාස්ටික්|kg'''),
  Industry('beauty', BusinessType.manufacturer, 'Health, paper and more', 'Beauty products', 'Creams, shampoo, hair oil', _supply, units: ['each', 'bottle', 'box'], details: [_weight, bestBefore, _batch], freshDays: 60, planDays: 14, items: '''
# Skin
Face cream|මුහුණට ක්‍රීම්
Face wash|ෆේස් වොෂ්
Body lotion|බොඩි ලෝෂන්|bottle
# Hair
Hair oil|හිසකෙස් තෙල්|bottle
Shampoo|ෂැම්පු|bottle
~Bottles|බෝතල්
~Labels|ලේබල්
~Coconut oil|පොල් තෙල්|L'''),
  Industry('ayurveda', BusinessType.manufacturer, 'Health, paper and more', 'Herbal and ayurveda', 'Oils, balms, herbal drinks', _supply, units: ['bottle', 'pack', 'each'], details: [_weight, bestBefore, _batch], freshDays: 60, planDays: 14, items: '''
# Herbal
Herbal oil|ඖෂධීය තෙල්|bottle
Balm|බාම්
Herbal drink packets|බෙහෙත් පානය|pack
Paspanguwa|පස්පංගුව|pack
Herbal porridge|කොළ කැඳ|pack
Gotukola powder|ගොටුකොළ කුඩු|pack
~Herbs|ඖෂධ පැළෑටි|kg
~Bottles|බෝතල්'''),
  Industry('packaging', BusinessType.manufacturer, 'Health, paper and more', 'Bags and packaging', 'Boxes, paper bags, polythene', _supply, units: ['each', 'pack', 'kg', 'roll', 'box'], details: [_measure, _thick, _colour], bill: [_bDesign, _bPo], low: 100, planDays: 14, items: '''
# Bags
Paper bag|කඩදාසි බෑගය
Shopping bag|ෂොපින් බෑග්|kg
Cloth bag|රෙදි බෑගය
# Boxes
Cardboard box|කාඩ්බෝඩ් පෙට්ටිය
Cake box|කේක් පෙට්ටිය
Lunch sheets|ලන්ච් ෂීට්|pack
~Paper|කඩදාසි|kg
~Glue|ගම්|L'''),
  Industry('printing', BusinessType.manufacturer, 'Health, paper and more', 'Printing and labels', 'Bill books, cards, banners', _supply, units: ['each', 'box', 'sq ft', 'book'], details: [_measure], bill: [_bDesign, _bPo, _bReady], off: {'stock'}, items: '''
# Printing
-Bill book|බිල් පොත|book
-Business cards (100)|ව්‍යාපාරික කාඩ් 100|box
-Labels|ලේබල්
-Banner|බැනර්|sq ft
-Leaflets|අත් පත්‍රිකා
-Wedding cards|මංගල පත්‍ර
-T-shirt printing|ටී ෂර්ට් ප්‍රින්ට්
~Paper|කඩදාසි|kg
~Ink|තීන්ත|L'''),
  Industry('books', BusinessType.manufacturer, 'Health, paper and more', 'Books and stationery', 'Exercise books, pens, files', _supply, units: ['each', 'dozen', 'box'], details: [_pages, _colour], bill: [_bPo], low: 50, planDays: 30, items: '''
# Books
Exercise book|අභ්‍යාස පොත
CR book|CR පොත
Drawing book|චිත්‍ර පොත
# Others
Envelopes|ලියුම් කවර|box
File cover|ෆයිල් කවරය
Pens|පෑන්|box
~Paper|කඩදාසි|kg
~Covers|කවර'''),
  Industry('toys', BusinessType.manufacturer, 'Health, paper and more', 'Toys and crafts', 'Wooden toys, masks, gifts', _supply, units: ['each', 'set', 'box'], details: [_material, _age, _colour], low: 5, planDays: 30, items: '''
# Toys
Wooden toy|ලී සෙල්ලම් බඩු
Soft toy|සොෆ්ට් ටෝයි
Puzzle|පසල්
# Crafts
Wooden mask|ලී වෙස් මුහුණ
Wooden elephant|ලී අලියා
Reed basket|පන් කූඩය
~Wood|ලී|sq ft
~Paint|පින්තාරු|L'''),
  Industry('electrical', BusinessType.manufacturer, 'Health, paper and more', 'Electrical and phone goods', 'Bulbs, wires, chargers', _supply, units: ['each', 'box', 'm', 'roll'], details: [_brand, _model, _warranty, _batch], bill: [_bPo], low: 10, planDays: 30, items: '''
# Electrical
LED bulb|LED බල්බ්
Plug|ප්ලග්
Extension cord|එක්ස්ටෙන්ෂන් කෝඩ්
Wire|වයර්|m
# Phone
Charger|චාජරය
Charging cable|චාජ් වයරය
Phone cover|ෆෝන් කවරය'''),
  Industry('parts', BusinessType.manufacturer, 'Health, paper and more', 'Vehicle parts and tyres', 'Parts, tyres, batteries', _supply, units: ['each', 'set', 'box'], details: [_brand, _fits, _serial, _warranty], bill: [_bPo], low: 4, planDays: 30, items: '''
# Parts
Brake pads|බ්‍රේක් පෑඩ්|set
Filters|ෆිල්ටර්
Tyre|ටයර්
Rebuilt tyre|රීබිල්ට් ටයර්
Battery|බැටරි
Seat cover|සීට් කවර|set'''),
  Industry('chemicals', BusinessType.manufacturer, 'Health, paper and more', 'Paint, glue and fertiliser', 'Paint, thinner, fertiliser', _supply, units: ['L', 'kg', 'can', 'bag'], details: [_colour, _weight, _batch], bill: [_bLorry], low: 10, planDays: 14, items: '''
# Paint
Wall paint|බිත්ති පින්තාරු|can
Wood paint|ලී පින්තාරු|can
Thinner|තිනර්|L
# Other
Glue|ගම්|can
Fertiliser|පොහොර|bag
Compost|කොම්පෝස්ට්|bag'''),
  Industry('gas', BusinessType.manufacturer, 'Health, paper and more', 'Gas and firewood', 'Gas cylinders, charcoal, firewood', _supply, units: ['each', 'kg', 'bag', 'load'], details: [_weight], bill: [_bCans, _bLorry], off: {'production'}, low: 5, planDays: 5, items: '''
# Gas
Gas 12.5 kg|ගෑස් 12.5 kg
Gas 5 kg|ගෑස් 5 kg
Gas 2.3 kg|ගෑස් 2.3 kg
# To burn
Charcoal|අඟුරු|bag
Firewood|දර|load'''),
  Industry('distributor', BusinessType.manufacturer, 'Health, paper and more', 'Distributor', 'Delivers other brands to shops', _supply, units: ['each', 'box', 'pack', 'dozen'], details: [_brand, _packSize, bestBefore, _batch], bill: [_bLorry, _bDriver], off: {'production'}, freshDays: 30, low: 24, planDays: 10, items: '''
# Common goods
Milk powder|කිරි පිටි|pack
Biscuits|බිස්කට්|box
Noodles|නූඩ්ල්ස්|box
Soap|සබන්|box
Soft drinks|බීම|box
Washing powder|සේදුම් කුඩු|box'''),
  Industry('makeOther', BusinessType.manufacturer, 'Health, paper and more', 'Something else', 'Any other product', _supply, units: ['each', 'kg', 'L', 'm', 'pack', 'box', 'dozen', 'bag', 'set']),
];
