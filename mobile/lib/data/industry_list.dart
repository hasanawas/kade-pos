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
const _year = Detail('Year', hint: '2018', onName: true);
const _reg = Detail('Registration number', hint: 'CAB-1234', onName: true);
const _chassis = Detail('Chassis number');
const _engine = Detail('Engine number');
const _kmDone = Detail('Kilometres done', hint: 'e.g. 65,000');
const _fuel = Detail('Fuel type', hint: 'Petrol, diesel, hybrid');
const _gear = Detail('Gear', hint: 'Auto or manual');
const _owners = Detail('Owners before', hint: 'e.g. 1');
const _auction = Detail('Auction grade', hint: 'e.g. 4.5 B');
const _tyreSize = Detail('Tyre size', hint: 'e.g. 185/65 R15', onName: true);
const _shade = Detail('Colour or shade', hint: 'White, Cream', onName: true, many: true);
const _gram = Detail('Weight in grams', hint: 'e.g. 8.2');
const _watts = Detail('Watts', hint: '9 W, 12 W', onName: true, many: true);
const _strength = Detail('Strength', hint: '250 mg, 500 mg', onName: true, many: true);
const _address = Detail('Where it is', hint: 'e.g. Kaduwela');
const _land = Detail('Land size', hint: 'e.g. 10 perches');
const _rooms = Detail('Rooms', hint: 'e.g. 3');
const _deed = Detail('Deed number');
const _breed = Detail('Breed', hint: 'e.g. Labrador');
const _petAge = Detail('Age', hint: 'e.g. 8 weeks');
const _vaccine = Detail('Vaccines given');
const _condition = Detail('Condition', hint: 'New or used');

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
const _bNic = Detail('Their ID card number');
const _bLease = Detail('Leasing company');
const _bGiven = Detail('Given with it', hint: 'e.g. book, two keys, jack');
const _bLicence = Detail('Driving licence number');
const _bFrom = Detail('From', date: true);
const _bUntil = Detail('Until', date: true);
const _bKmOut = Detail('Kilometres when taken');
const _bDeposit = Detail('Deposit to give back', hint: 'e.g. 10,000');
const _bRoute = Detail('From where to where', hint: 'e.g. Colombo to Kandy');
const _bDay = Detail('Day of the work', date: true);
const _bWhere = Detail('Where is the work');
const _bNext = Detail('Next visit', date: true);
const _bPaper = Detail('What it is for');
const _bRoom = Detail('Room number');
const _bIn = Detail('Check in', date: true);
const _bOut = Detail('Check out', date: true);
const _bPassport = Detail('Passport number');
const _bPatient = Detail('Patient name');
const _bDoctor = Detail('Doctor');
const _bPower = Detail('Lens power', hint: 'e.g. -1.25');
const _bMember = Detail('Member number');
const _bPet = Detail('Animal and its name', hint: 'e.g. dog, Rocky');
const _bCourier = Detail('Courier and parcel number');
const _bPermit = Detail('Timber permit number');
const _bContainer = Detail('Container number');
const _bCountry = Detail('Country');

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
  'carsale': ['Advertising', 'Commission to staff', 'Vehicle repairs', 'Insurance', 'Cleaning'],
  'bikesale': ['Advertising', 'Commission to staff', 'Vehicle repairs'],
  'bicycles': ['Tools', 'Advertising'],
  'tyreshop': ['Tools', 'Machine repairs'],
  'carwash': ['Soap and polish', 'Machine repairs'],
  'rentcar': ['Vehicle insurance', 'Vehicle repairs', 'Advertising'],
  'transport': ['Fuel', 'Vehicle repairs', 'Vehicle insurance'],
  'butcher': ['Ice', 'Fridge repairs', 'Bags and packing'],
  'fruitstall': ['Market fees', 'Bags and packing'],
  'streetfood': ['Gas', 'Market fees', 'Bags and packing'],
  'healthfood': ['Bags and packing', 'Advertising'],
  'cosmetics': ['Advertising', 'Bags and packing'],
  'jewelshop': ['Insurance', 'Security', 'Advertising'],
  'babyshop': ['Bags and packing', 'Advertising'],
  'bridal': ['Towels and laundry', 'Advertising'],
  'tattoo': ['Oils and creams', 'Towels and laundry', 'Commission to staff'],
  'computers': ['Tools', 'Software', 'Advertising'],
  'electrician': ['Tools', 'Fuel', 'Small parts'],
  'itservice': ['Software', 'Advertising'],
  'office': ['Software', 'Paper'],
  'photo': ['Camera repairs', 'Software', 'Advertising'],
  'daycare': ['Food for children', 'Toys and books', 'Cleaning'],
  'cleaners': ['Cleaning things', 'Uniforms', 'Fuel'],
  'hardware': ['Delivery', 'Store rent'],
  'paintshop': ['Machine repairs', 'Delivery'],
  'electricshop': ['Advertising', 'Delivery'],
  'furnitureshop': ['Delivery', 'Advertising'],
  'tileshop': ['Delivery', 'Store rent'],
  'curtains': ['Machine repairs', 'Delivery'],
  'builder': ['Tools', 'Daily wages', 'Fuel', 'Insurance'],
  'property': ['Advertising', 'Fuel', 'Commission to staff'],
  'houserent': ['House repairs', 'Cleaning'],
  'guesthouse': ['Towels and laundry', 'Cleaning', 'Booking site fees', 'Gas'],
  'travel': ['Fuel', 'Advertising', 'Permits'],
  'hall': ['Cleaning', 'Decorations', 'Extra helpers'],
  'hiregoods': ['Vehicle repairs', 'Repairs', 'Store rent'],
  'band': ['Instrument repairs', 'Fuel', 'Advertising'],
  'clinic': ['Medicines', 'Cleaning', 'Permits'],
  'dental': ['Medicines', 'Machine repairs', 'Cleaning'],
  'pharmacy': ['Permits', 'Fridge repairs', 'Insurance'],
  'optician': ['Machine repairs', 'Advertising'],
  'gym': ['Machine repairs', 'Cleaning', 'Advertising'],
  'sportshop': ['Advertising', 'Bags and packing'],
  'petshop': ['Animal food', 'Medicine and vet', 'Cleaning'],
  'vet': ['Medicines', 'Cleaning'],
  'farmmachine': ['Fuel', 'Machine repairs', 'Drivers'],
  'secondhand': ['Repairs', 'Delivery', 'Advertising'],
  'religious': ['Bags and packing', 'Delivery'],
  'agrishop': ['Store rent', 'Permits'],
  'onlineshop': ['Packing', 'Delivery', 'Advertising'],
  'homeTeach': ['Printing notes', 'Advertising'],
  'homeBeauty': ['Oils and creams', 'Delivery', 'Advertising'],
  'homeGarden': ['Animal food', 'Fertiliser', 'Packing'],
  'vehicleimport': ['Port and duty fees', 'Advertising', 'Vehicle insurance', 'Commission to staff'],
  'machines': ['Store rent', 'Tools', 'Permits'],
  'bodybuild': ['Welding gas', 'Tools', 'Machine repairs'],
  'oils': ['Store rent', 'Safety items'],
  'noodles': ['Gas', 'Machine repairs', 'Health permits'],
  'honey': ['Firewood', 'Bottles and labels'],
  'readymix': ['Gas', 'Cold room', 'Health permits'],
  'sugarsalt': ['Store rent', 'Drivers'],
  'bakingthings': ['Store rent', 'Packing'],
  'betel': ['Permits', 'Extra helpers'],
  'mushroom': ['Shed repairs', 'Packing'],
  'seeds': ['Store rent', 'Permits'],
  'livestock': ['Animal food', 'Medicine and vet', 'Shed repairs'],
  'bedlinen': ['Machine repairs', 'Piece work pay'],
  'sewingthings': ['Store rent', 'Packing'],
  'timber': ['Machine repairs', 'Permits', 'Drivers'],
  'roofing': ['Store rent', 'Machine repairs', 'Drivers'],
  'tiles': ['Store rent', 'Machine repairs'],
  'pantry': ['Tools', 'Daily wages', 'Fuel'],
  'solar': ['Tools', 'Store rent', 'Insurance'],
  'medical': ['Permits', 'Cold room', 'Insurance'],
  'babypaper': ['Machine repairs', 'Store rent'],
  'computersupply': ['Store rent', 'Insurance', 'Advertising'],
  'kitchenelectric': ['Store rent', 'Insurance', 'Drivers'],
  'sportsupply': ['Machine repairs', 'Advertising'],
  'signs': ['Tools', 'Ink', 'Machine repairs'],
  'giftsupply': ['Packing', 'Advertising'],
  'scrap': ['Permits', 'Extra helpers', 'Drivers'],
  'coirexport': ['Port and duty fees', 'Product testing', 'Permits'],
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
  Industry('butcher', BusinessType.grocery, 'Food and drink', 'Fish and meat shop', 'Fish, chicken, beef, mutton', _shop, units: ['kg', 'each', 'pack'], details: [_caught, bestBefore], freshDays: 1, low: 5, planDays: 1, items: '''
# Fish
Fish|මාළු|kg
Tuna|කෙලවල්ලා|kg
Prawns|ඉස්සෝ|kg
Dried fish|කරවල|kg
# Meat
Chicken|කුකුල් මස්|kg
Beef|හරක් මස්|kg
Mutton|එළු මස්|kg
Pork|ඌරු මස්|kg'''),
  Industry('fruitstall', BusinessType.retail, 'Food and drink', 'Fruit and vegetable stall', 'Bananas, mangoes, carrots, greens', _shop, units: ['kg', 'each', 'bunch'], details: [bestBefore], freshDays: 2, low: 5, planDays: 1, items: '''
# Fruit
Bananas|කෙසෙල්|kg
Mangoes|අඹ|kg
Papaya|පැපොල්|kg
Pineapple|අන්නාසි
Watermelon|කොමඩු|kg
# Vegetables
Carrots|කැරට්|kg
Beans|බෝංචි|kg
Tomatoes|තක්කාලි|kg
Greens|පලා|bunch'''),
  Industry('streetfood', BusinessType.restaurant, 'Food and drink', 'Food cart or stall', 'Kottu, isso wade, burgers, gram', _shop, units: ['each', 'kg'], on: {'menuGrid'}, planDays: 1, items: '''
# To eat
-Chicken kottu|චිකන් කොත්තු
-Isso wade|ඉස්සෝ වඩේ
-Burger|බර්ගර්
-Hot dog|හොට් ඩෝග්
-Boiled gram|තම්බපු කඩල
-Fries|ෆ්‍රයිස්
# Drinks
-Fresh juice|නැවුම් ජූස්
Soft drink (bottle)|බීම බෝතලය'''),
  Industry('healthfood', BusinessType.retail, 'Food and drink', 'Tea, spices and dry food', 'Tea, cashew, dates, spices', _shop, units: ['pack', 'kg', 'g'], details: [_weight, _grade, bestBefore], freshDays: 30, low: 5, planDays: 14, items: '''
# Dry food
Tea (packet)|තේ පැකට්|pack
Cashew nuts|කජු|kg
Dates|රට ඉඳි|kg
Raisins|වියළි මිදි|kg
# Spices
Cinnamon|කුරුඳු|pack
Pepper|ගම්මිරිස්|pack
Cardamom|එනසාල්|pack'''),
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
  Industry('cosmetics', BusinessType.retail, 'Beauty and clothes', 'Cosmetics and perfume', 'Creams, make-up, perfume', _shop, details: [_brand, _shade, _weight, bestBefore], freshDays: 60, low: 3, planDays: 30, items: '''
# Face
Face cream|මුහුණට ක්‍රීම්
Face wash|ෆේස් වොෂ්
Lipstick|ලිප්ස්ටික්
Foundation|ෆවුන්ඩේෂන්
Sunscreen|සන් ක්‍රීම්
# Hair and body
Shampoo|ෂැම්පු
Body lotion|බොඩි ලෝෂන්
Perfume|සුවඳ විලවුන්'''),
  Industry('jewelshop', BusinessType.retail, 'Beauty and clothes', 'Jewellery and watches', 'Gold, silver, fancy, watches', _shop, units: ['each', 'pair', 'set', 'g'], details: [_karat, _gram, _size, _serial, _warranty], bill: [_bNic, _bReady], low: 1, planDays: 30, items: '''
# Gold and silver
Ring|මුද්ද
Chain|මාලය
Earrings|කරාබු|pair
Bangle|වළල්ල
Silver chain|රිදී මාලය
# Watches
Men's watch|පිරිමි ඔරලෝසුව
Ladies' watch|කාන්තා ඔරලෝසුව
# Work
-Making charge|වැඩ කුලිය
-Cleaning and polish|පොලිෂ් කිරීම'''),
  Industry('babyshop', BusinessType.retail, 'Beauty and clothes', 'Baby and child things', 'Baby clothes, nappies, toys', _shop, units: ['each', 'pack', 'set'], details: [_size, _colour, _age, _brand], low: 3, planDays: 14, items: '''
# Clothes
Baby suit|ළදරු ඇඳුම් කට්ටලය|set
Children's dress|ළමා ගවුම
# For babies
Nappies|නැපි|pack
Feeding bottle|කිරි බෝතලය
Baby soap|ළදරු සබන්
Baby blanket|ළදරු පොරවනය
# Toys
Soft toy|සොෆ්ට් ටෝයි'''),
  Industry('bridal', BusinessType.services, 'Beauty and clothes', 'Bridal and suit hire', 'Bridal wear, suits, saree dressing', _shop, units: ['each', 'day', 'set'], details: [_size, _colour], bill: [_bEvent, _bDay, _bUntil, _bMeasure, _bDeposit], on: {'orders'}, items: '''
# Hire
-Bridal saree|මංගල සාරිය
-Wedding suit|මංගල සූට් එක
-Kandyan suit|නිළමේ ඇඳුම
-Jewellery set|ආභරණ කට්ටලය|set
# Work
-Bridal dressing|මනාලිය හැඩ ගැන්වීම
-Saree dressing|සාරි ඇන්දවීම'''),
  Industry('tattoo', BusinessType.services, 'Beauty and clothes', 'Spa, nails and massage', 'Massage, facials, nail art', _shop, units: ['each', 'hour'], details: [_time], bill: [_bBy, _bNext], items: '''
# Spa
-Body massage|ශරීර සම්බාහනය|hour
-Head massage|හිස සම්බාහනය
-Foot massage|පාද සම්බාහනය
-Facial|ෆේෂල්
# Nails
-Manicure|මැනිකියුර්
-Pedicure|පෙඩිකියුර්
-Nail art|නේල් ආට්'''),
  Industry('carsale', BusinessType.retail, 'Vehicles', 'Cars and vans for sale', 'New and used cars, vans, lorries', _shop, word: 'Vehicles', details: [_reg, _year, _chassis, _engine, _kmDone, _fuel, _gear, _colour, _owners], bill: [_bNic, _reg, _chassis, _engine, _bLease, _bGiven], low: 0, single: true, items: '''
# Cars
Toyota Aqua|ටොයෝටා ඇක්වා
Toyota Vitz|ටොයෝටා විට්ස්
Toyota Prius|ටොයෝටා ප්‍රියස්
Toyota Axio|ටොයෝටා ඇක්සියෝ
Suzuki Wagon R|සුසුකි වැගන් ආර්
Suzuki Alto|සුසුකි ඇල්ටෝ
Honda Vezel|හොන්ඩා වෙසල්
Honda Fit|හොන්ඩා ෆිට්
# Vans and lorries
Toyota HiAce van|ටොයෝටා හයිඒස් වෑන්
Suzuki Every van|සුසුකි එවරි වෑන්
Lorry|ලොරිය
Cab (pickup)|කැබ් රථය'''),
  Industry('bikesale', BusinessType.retail, 'Vehicles', 'Bikes and three wheelers for sale', 'New and used, scooters too', _shop, word: 'Vehicles', details: [_reg, _year, _chassis, _engine, _kmDone, _colour, _owners], bill: [_bNic, _reg, _chassis, _engine, _bLease, _bGiven], low: 0, single: true, items: '''
# Bikes
Bajaj Pulsar|බජාජ් පල්සර්
Bajaj CT 100|බජාජ් සීටී 100
Hero Splendor|හීරෝ ස්ප්ලෙන්ඩර්
Yamaha FZ|යමහා FZ
# Scooters
Honda Dio|හොන්ඩා ඩියෝ
TVS Ntorq|ටීවීඑස් එන්ටෝක්
Electric scooter|විදුලි ස්කූටරය
# Three wheelers
Bajaj three wheeler|බජාජ් ත්‍රීවීල්
Piaggio three wheeler|පියාජියෝ ත්‍රීවීල්'''),
  Industry('garage', BusinessType.services, 'Vehicles', 'Garage', 'Vehicle repair and service', _shop, units: ['each', 'set', 'L'], bill: [_bVehicle, _bKm, _bProblem, _bReady], on: {'stock', 'orders'}, low: 3, planDays: 14, items: '''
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
  Industry('vehicleparts', BusinessType.retail, 'Vehicles', 'Vehicle parts', 'Bike, three wheeler and car parts', _shop, units: ['each', 'set', 'L'], details: [_brand, _fits, _warranty], low: 2, planDays: 30, items: '''
# Parts
Brake pads|බ්‍රේක් පෑඩ්|set
Spark plug|ස්පාර්ක් ප්ලග්
Tube|ටියුබ්
Tyre|ටයර්
Side mirror|සයිඩ් මිරර්
Battery|බැටරි
# Oil
Engine oil|එන්ජින් ඔයිල්|L'''),
  Industry('bicycles', BusinessType.retail, 'Vehicles', 'Bicycles', 'Bicycles, parts, repairs', _shop, details: [_size, _brand, _colour, _warranty], low: 2, planDays: 30, items: '''
# Bicycles
Adult bicycle|වැඩිහිටි පාපැදිය
Child bicycle|ළමා පාපැදිය
Mountain bike|මවුන්ටන් බයික්
# Parts and work
Bicycle tyre|පාපැදි ටයරය
Bicycle tube|පාපැදි ටියුබය
Chain|දම්වැල
-Puncture repair|පැච් දැමීම
-Full repair|සම්පූර්ණ අලුත්වැඩියාව'''),
  Industry('tyreshop', BusinessType.retail, 'Vehicles', 'Tyres and batteries', 'Tyres, tubes, batteries, wheel balance', _shop, units: ['each', 'set'], details: [_tyreSize, _brand, _warranty, _serial], bill: [_bVehicle, _bKm], low: 4, planDays: 14, items: '''
# Tyres
Car tyre|කාර් ටයරය
Three wheeler tyre|ත්‍රීවීල් ටයරය
Motorbike tyre|බයික් ටයරය
Tube|ටියුබය
# Batteries
Car battery|කාර් බැටරිය
Motorbike battery|බයික් බැටරිය
# Work
-Puncture repair|පැච් දැමීම
-Wheel balance|වීල් බැලන්ස්
-Wheel alignment|වීල් ඇලයින්මන්ට්'''),
  Industry('carwash', BusinessType.services, 'Vehicles', 'Vehicle wash', 'Wash, vacuum, polish', _shop, bill: [_bVehicle, _bBy], items: '''
# Wash
-Car wash|කාර් සේදීම
-Van wash|වෑන් සේදීම
-Motorbike wash|බයික් සේදීම
-Three wheeler wash|ත්‍රීවීල් සේදීම
# More
-Vacuum|වැකියුම් කිරීම
-Polish|පොලිෂ් කිරීම
-Full clean inside|ඇතුළ සම්පූර්ණ පිරිසිදු කිරීම'''),
  Industry('rentcar', BusinessType.services, 'Vehicles', 'Vehicles for rent', 'Cars, vans, bikes by the day', _shop, word: 'Vehicles', units: ['day', 'week', 'month', 'km'], details: [_reg, _brand, _colour], bill: [_bNic, _bLicence, _bFrom, _bUntil, _bKmOut, _bDeposit], on: {'orders'}, items: '''
# By the day
-Car|කාර් එක|day
-Van|වෑන් එක|day
-Motorbike|බයික් එක|day
-Three wheeler|ත්‍රීවීල් එක|day
# Extra
-Extra kilometres|අමතර කිලෝමීටර්|km
-Driver for a day|දවසකට රියදුරෙක්|day'''),
  Industry('transport', BusinessType.services, 'Vehicles', 'Lorry, van and taxi hire', 'Hires, moving houses, school vans', _shop, word: 'Hires', units: ['trip', 'km', 'day', 'month'], bill: [_bRoute, _bDay, _bVehicle, _bDriver], on: {'orders'}, items: '''
# Hires
-Lorry hire|ලොරි හයර්|trip
-Van hire|වෑන් හයර්|trip
-Taxi hire|ටැක්සි හයර්|km
-Airport trip|ගුවන් තොටුපළ ගමන|trip
-Moving house|ගෙවල් මාරු කිරීම|trip
# Every month
-School van|පාසල් වෑන්|month
-Office van|කාර්යාල වෑන්|month'''),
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
  Industry('computers', BusinessType.retail, 'Phones, repairs and work', 'Computers and CCTV', 'Laptops, printers, cameras', _shop, details: [_brand, _model, _warranty, _serial], bill: [_serial, _bWhere], low: 1, planDays: 30, items: '''
# Computers
Laptop|ලැප්ටොප්
Desktop computer|ඩෙස්ක්ටොප් පරිගණකය
Printer|ප්‍රින්ටරය
Mouse|මවුස්
Keyboard|කීබෝඩ්
Pen drive|පෙන් ඩ්‍රයිව්
# Cameras
CCTV camera|CCTV කැමරාව
CCTV set|CCTV කට්ටලය
-Fixing the cameras|කැමරා සවි කිරීම
-Computer repair|පරිගණක හැදීම'''),
  Industry('electrician', BusinessType.services, 'Phones, repairs and work', 'Electrician, plumber, AC repair', 'Work at houses and shops', _shop, units: ['each', 'hour', 'day', 'visit'], bill: [_bWhere, _bProblem, _bDay, _bBy], on: {'orders', 'stock'}, low: 2, items: '''
# Work
-Visit charge|ගමන් ගාස්තුව|visit
-House wiring|ගෙදර වයරින්
-Fix a fan or light|ෆෑන් හෝ ලයිට් සවි කිරීම
-Pipe repair|බට හැදීම
-Water motor repair|වතුර මෝටර් හැදීම
-AC service|AC සර්විස්
# Things used
Switch|ස්විචය
Tap|කරාමය'''),
  Industry('itservice', BusinessType.services, 'Phones, repairs and work', 'Design, websites and IT', 'Logos, websites, social media', _shop, units: ['each', 'hour', 'month', 'page'], bill: [_bDesign, _bReady, _bNext], on: {'orders'}, off: {'stock'}, items: '''
# Design
-Logo design|ලෝගෝ ඩිසයින්
-Post design|පෝස්ට් ඩිසයින්
-Video editing|වීඩියෝ එඩිට් කිරීම
# Websites
-Website|වෙබ් අඩවිය
-Website care|වෙබ් අඩවි නඩත්තුව|month
-Social media care|සමාජ මාධ්‍ය බලාගැනීම|month'''),
  Industry('office', BusinessType.services, 'Phones, repairs and work', 'Lawyer, accountant or office work', 'Fees, papers, tax, translations', _shop, units: ['each', 'hour', 'month', 'page'], bill: [_bPaper, _bNic, _bNext], off: {'stock'}, items: '''
# Fees
-First meeting|පළමු හමුව
-Letter or agreement|ලිපිය හෝ ගිවිසුම
-Monthly accounts|මාසික ගිණුම්|month
-Tax return|බදු වාර්තාව
-Translation|පරිවර්තනය|page
-Form filling|පෝරම පිරවීම'''),
  Industry('photo', BusinessType.services, 'Phones, repairs and work', 'Photographer and video', 'Weddings, birthdays, studio', _shop, units: ['each', 'hour', 'day'], bill: [_bEvent, _bDay, _bWhere, _bReady], on: {'orders'}, off: {'stock'}, items: '''
# Events
-Wedding photos|මංගල ඡායාරූප
-Birthday photos|උපන්දින ඡායාරූප
-Pre-shoot|ප්‍රී ෂූට්
-Video|වීඩියෝ
# Studio
-ID photos|හැඳුනුම්පත් ඡායාරූප
-Album|ඇල්බමය
-Photo frame|පින්තූර රාමුව'''),
  Industry('daycare', BusinessType.services, 'Phones, repairs and work', 'Daycare and preschool', 'Monthly fees, meals, trips', _shop, units: ['month', 'day', 'each'], bill: [_bStudent, _bMonth], off: {'stock'}, items: '''
# Fees
-Monthly fee|මාසික ගාස්තුව|month
-One day|එක දවසක්|day
-Joining fee|ඇතුළත් වීමේ ගාස්තුව
-Meals|කෑම|month
-Trip|චාරිකාව'''),
  Industry('cleaners', BusinessType.services, 'Phones, repairs and work', 'Cleaning, garden and security work', 'For houses and offices', _shop, units: ['each', 'hour', 'day', 'month'], bill: [_bWhere, _bDay, _bPeople], on: {'orders'}, off: {'stock'}, items: '''
# Cleaning
-House cleaning|ගෙදර පිරිසිදු කිරීම
-Office cleaning|කාර්යාල පිරිසිදු කිරීම|month
-Sofa cleaning|සෝෆා පිරිසිදු කිරීම
-Water tank cleaning|වතුර ටැංකි සේදීම
# Other
-Grass cutting|තණකොළ කැපීම
-Pest control|කෘමි පාලනය
-Security guard|ආරක්ෂක නිලධාරී|month'''),
  Industry('farmmachine', BusinessType.services, 'Phones, repairs and work', 'Farm machine work', 'Tractor, harvester, digger', _shop, units: ['acre', 'hour', 'day', 'trip'], bill: [_bWhere, _bDay, _bDriver], on: {'orders'}, off: {'stock'}, items: '''
# Work
-Ploughing|සී සෑම|acre
-Harvesting|අස්වනු නෙළීම|acre
-Backhoe (digging)|බැකෝ වැඩ|hour
-Tractor trailer|ට්‍රැක්ටර් ට්‍රේලරය|trip
-Water pump|වතුර පොම්පය|day'''),
  Industry('hardware', BusinessType.retail, 'House and building', 'Hardware shop', 'Cement, nails, pipes, tools', _shop, units: ['each', 'kg', 'bag', 'm', 'L', 'cube'], details: [_size, _brand, _measure], bill: [_bSite, _bLorry], low: 5, planDays: 14, items: '''
# Building
Cement|සිමෙන්ති|bag
Sand|වැලි|cube
Steel bar|යකඩ කම්බි
Roofing sheet|වහල තහඩු
# Small things
Nails|ඇණ|kg
PVC pipe|PVC බටය
Hammer|මිටිය
Door lock|දොර අගුල
Binding wire|බයින්ඩින් වයර්|kg'''),
  Industry('paintshop', BusinessType.retail, 'House and building', 'Paint shop', 'Paint, brushes, thinner', _shop, units: ['can', 'L', 'each'], details: [_shade, _brand, _weight], low: 4, planDays: 14, items: '''
# Paint
Wall paint|බිත්ති පින්තාරු|can
Wood paint|ලී පින්තාරු|can
Filler|ෆිලර්|can
Thinner|තිනර්|L
# Tools
Paint brush|පින්තාරු බුරුසුව
Roller|රෝලරය
Sandpaper|වැලි කඩදාසි'''),
  Industry('electricshop', BusinessType.retail, 'House and building', 'Electrical shop', 'Bulbs, wire, switches, fans', _shop, units: ['each', 'm', 'box'], details: [_brand, _watts, _warranty], low: 5, planDays: 14, items: '''
# Lights
LED bulb|LED බල්බය
Tube light|ටියුබ් ලයිට්
# Wiring
Wire|වයර්|m
Switch|ස්විචය
Plug point|ප්ලග් පොයින්ට්
Trip switch|ට්‍රිප් ස්විචය
# Bigger things
Ceiling fan|සිවිලිං ෆෑන්
Rice cooker|රයිස් කුකර්
Kettle|කේතලය'''),
  Industry('furnitureshop', BusinessType.retail, 'House and building', 'Furniture shop', 'Beds, sofas, tables, mattresses', _shop, units: ['each', 'set'], details: [_material, _measure, _colour, _warranty], bill: [_bSite, _bReady], low: 1, planDays: 30, items: '''
# Furniture
Bed|ඇඳ
Mattress|මෙට්ටය
Sofa set|සෝෆා කට්ටලය|set
Dining table|කෑම මේසය
Chair|පුටුව
Cupboard|අල්මාරිය
Office table|කාර්යාල මේසය'''),
  Industry('tileshop', BusinessType.retail, 'House and building', 'Tiles, bathroom and glass', 'Tiles, basins, taps, mirrors', _shop, units: ['each', 'box', 'sq ft', 'bag', 'set'], details: [_measure, _colour, _brand], bill: [_bSite, _bLorry], low: 10, planDays: 30, items: '''
# Tiles
Floor tile|බිම ටයිල්|box
Wall tile|බිත්ති ටයිල්|box
Tile glue|ටයිල් ගම්|bag
# Bathroom
Toilet set|වැසිකිළි කට්ටලය|set
Wash basin|බේසම
Tap|කරාමය
Mirror|කණ්ණාඩිය
Glass|වීදුරු|sq ft'''),
  Industry('curtains', BusinessType.retail, 'House and building', 'Curtains and carpets', 'Curtains, blinds, bed sheets', _shop, units: ['each', 'm', 'set', 'sq ft'], details: [_measure, _colour, _material], bill: [_bSite, _bMeasure, _bReady], on: {'orders'}, low: 2, planDays: 30, items: '''
# Curtains
Curtain cloth|තිර රෙදි|m
-Curtain sewing|තිර රෙදි මැසීම
Curtain pole|තිර පොල්ල
Blinds|බ්ලයින්ඩ්ස්|sq ft
# For the home
Bed sheet|ඇඳ ඇතිරිල්ල
Pillow|කොට්ටය
Carpet|කාපට් එක'''),
  Industry('builder', BusinessType.services, 'House and building', 'Builder or contractor', 'Houses, repairs, painting, tiling', _shop, units: ['each', 'sq ft', 'day', 'cube'], bill: [_bWhere, _bDay, _bReady], on: {'orders'}, off: {'stock'}, items: '''
# Work
-Building work|ගොඩනැගිලි වැඩ|sq ft
-Painting work|පින්තාරු කිරීම|sq ft
-Tile laying|ටයිල් ඇල්ලීම|sq ft
-Roof work|වහල වැඩ|sq ft
-Mason for a day|මේසන් දවසකට|day
-Helper for a day|අත් උදව්කරු දවසකට|day'''),
  Industry('property', BusinessType.retail, 'House and building', 'Land and houses for sale', 'Land, houses, broker fees', _shop, word: 'Properties', units: ['each', 'perch', 'acre'], details: [_address, _land, _rooms, _deed], bill: [_bNic, _address, _deed], low: 0, single: true, items: '''
# For sale
Land|ඉඩම
House|ගෙය
Shop building|කඩ කාමරය
Apartment|මහල් නිවාසය
# Fees
-Broker fee|තැරැව් ගාස්තුව
-Showing fee|පෙන්වීමේ ගාස්තුව'''),
  Industry('houserent', BusinessType.services, 'House and building', 'Rooms, houses and shops for rent', 'Monthly rent, boarding, shops', _shop, word: 'Places', units: ['month', 'week', 'day'], details: [_address, _rooms], bill: [_bMonth, _bNic, _address, _bDeposit], off: {'stock'}, items: '''
# Rent
-House rent|ගෙවල් කුලිය|month
-Room rent|කාමර කුලිය|month
-Boarding place|බෝඩිං|month
-Shop rent|කඩ කුලිය|month
# Extra
-Electricity share|විදුලි බිලේ කොටස|month
-Water share|වතුර බිලේ කොටස|month'''),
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
  Industry('secondhand', BusinessType.retail, 'Home, gifts and more', 'Used things and antiques', 'Used furniture, phones, old things', _shop, details: [_condition, _brand, _colour, _warranty], bill: [_bNic], low: 0, single: true, items: '''
# Used things
Used furniture|පාවිච්චි කළ ගෘහ භාණ්ඩ
Used phone|පාවිච්චි කළ ෆෝන්
Used fridge|පාවිච්චි කළ ශීතකරණය
Used TV|පාවිච්චි කළ TV
Old brass lamp|පැරණි පිත්තල පහන'''),
  Industry('religious', BusinessType.retail, 'Home, gifts and more', 'Temple, church and religious things', 'Lamps, pirikara, statues, flowers', _shop, units: ['each', 'pack', 'set'], details: [_size, _material], bill: [_bEvent], low: 3, planDays: 14, items: '''
# Things
Ata pirikara|අට පිරිකර|set
Oil lamp|පොල් තෙල් පහන
Joss sticks|හඳුන්කූරු|pack
Statue|පිළිමය
Candles|ඉටිපන්දම්|pack
Flower basin|මල් වට්ටිය'''),
  Industry('agrishop', BusinessType.retail, 'Home, gifts and more', 'Farm shop', 'Fertiliser, seeds, farm tools', _shop, units: ['kg', 'bag', 'pack', 'each', 'bottle'], details: [_weight, bestBefore, _batch], freshDays: 60, low: 5, planDays: 14, items: '''
# For plants
Fertiliser|පොහොර|bag
Seeds (packet)|බීජ පැකට්|pack
Plant medicine|පැළ බෙහෙත්|bottle
Compost|කොම්පෝස්ට්|bag
# Tools and food
Mammoty|උදැල්ල
Spray tank|ඉසින ටැංකිය
Chicken food|කුකුල් කෑම|kg'''),
  Industry('clinic', BusinessType.services, 'Health, sport and pets', 'Doctor or clinic', 'Visits, tests, medicine', _shop, units: ['each', 'visit'], bill: [_bPatient, _bDoctor, _bNext], on: {'stock'}, low: 10, planDays: 14, items: '''
# Visits
-Doctor's fee|වෛද්‍ය ගාස්තුව|visit
-Second visit|දෙවන හමුවීම|visit
-Dressing a wound|තුවාල බෙහෙත් දැමීම
-Injection|එන්නත
# Tests
-Blood test|රුධිර පරීක්ෂණය
-Sugar test|සීනි පරීක්ෂණය
-Pressure check|ප්‍රෙෂර් බැලීම
# Medicine
Medicine|බෙහෙත්'''),
  Industry('dental', BusinessType.services, 'Health, sport and pets', 'Dentist', 'Filling, cleaning, braces', _shop, units: ['each', 'visit'], bill: [_bPatient, _bDoctor, _bNext], items: '''
# Work
-Check-up|පරීක්ෂාව|visit
-Tooth filling|දත් පිරවීම
-Taking out a tooth|දත් ගැලවීම
-Teeth cleaning|දත් පිරිසිදු කිරීම
-False teeth|බොරු දත්
-Braces|බ්‍රේසස්'''),
  Industry('pharmacy', BusinessType.retail, 'Health, sport and pets', 'Pharmacy', 'Medicine, baby things, first aid', _shop, units: ['each', 'pack', 'box', 'bottle'], details: [_strength, bestBefore, _batch], bill: [_bPatient, _bDoctor], freshDays: 90, low: 20, planDays: 14, items: '''
# Medicine
Tablets (card)|පෙති කාඩ්|pack
Syrup|සිරප්|bottle
Cream or balm|ක්‍රීම් හෝ බාම්
Vitamins|විටමින්|bottle
# Other
Plasters|ප්ලාස්ටර්|pack
Face masks|මුඛ ආවරණ|box
Thermometer|උෂ්ණත්වමානය
Baby milk powder|ළදරු කිරි පිටි|pack'''),
  Industry('optician', BusinessType.retail, 'Health, sport and pets', 'Glasses and eye care', 'Frames, lenses, eye tests', _shop, units: ['each', 'pair'], details: [_brand, _model, _colour], bill: [_bPatient, _bPower, _bReady], on: {'orders'}, low: 2, planDays: 30, items: '''
# Glasses
Frame|රාමුව
Lenses|කාච|pair
Sunglasses|අව් කණ්ණාඩි
Reading glasses|කියවීමේ කණ්ණාඩි
Contact lenses|කොන්ටැක්ට් ලෙන්ස්|pair
# Work
-Eye test|ඇස් පරීක්ෂාව
-Frame repair|රාමු හැදීම'''),
  Industry('gym', BusinessType.services, 'Health, sport and pets', 'Gym, yoga and sports', 'Members, courts, swimming, coaching', _shop, units: ['month', 'day', 'hour', 'each'], bill: [_bMember, _bMonth, _bUntil], off: {'stock'}, items: '''
# Members
-Monthly fee|මාසික ගාස්තුව|month
-Three months|මාස තුනක්
-One year|අවුරුද්දක්
-One day|එක දවසක්|day
# Other
-Personal trainer|පුද්ගලික පුහුණුකරු|month
-Court hire|පිටිය කුලියට|hour
-Yoga class|යෝගා පන්තිය|month'''),
  Industry('sportshop', BusinessType.retail, 'Health, sport and pets', 'Sports and music shop', 'Bats, balls, trophies, guitars', _shop, units: ['each', 'pair', 'set'], details: [_size, _brand, _colour], low: 2, planDays: 30, items: '''
# Sports
Cricket bat|ක්‍රිකට් පිත්ත
Ball|බෝලය
Badminton racket|බැඩ්මින්ටන් රැකට්
Football|පාපන්දුව
Trophy|කුසලානය
# Music
Guitar|ගිටාරය
Drum|බෙරය
Guitar strings|ගිටාර් තත්|set'''),
  Industry('petshop', BusinessType.retail, 'Health, sport and pets', 'Pets, fish and pet food', 'Dogs, birds, fish tanks, food', _shop, units: ['each', 'kg', 'pack', 'pair'], details: [_breed, _petAge, _colour, _vaccine], low: 2, planDays: 14, items: '''
# Animals
Puppy|බලු පැටියා
Kitten|පූස් පැටියා
Birds|කුරුල්ලෝ|pair
Aquarium fish|විසිතුරු මාළු
# Food and things
Dog food|බලු කෑම|kg
Fish food|මාළු කෑම|pack
Fish tank|මාළු ටැංකිය
Cage|කූඩුව'''),
  Industry('vet', BusinessType.services, 'Health, sport and pets', 'Animal doctor', 'Vaccines, treatment, grooming', _shop, units: ['each', 'visit'], bill: [_bPet, _bProblem, _bNext], on: {'stock'}, low: 5, items: '''
# Visits
-Check-up|පරීක්ෂාව|visit
-Vaccine|එන්නත
-Operation|සැත්කම
-Farm visit|ගොවිපළට යාම|visit
# Care
-Bath and hair cut|නෑවීම සහ රෝම කැපීම
Medicine|බෙහෙත්'''),
  Industry('guesthouse', BusinessType.services, 'Rooms, trips and events', 'Rooms and guest house', 'Rooms by the night, villas, homestay', {BusinessRole.shop, BusinessRole.both}, word: 'Rooms', units: ['night', 'day', 'hour', 'each'], details: [_rooms], bill: [_bRoom, _bIn, _bOut, _bPeople, _bNic], on: {'orders'}, off: {'stock'}, items: '''
# Rooms
-Single room|තනි කාමරය|night
-Double room|ද්විත්ව කාමරය|night
-Family room|පවුල් කාමරය|night
-AC room|AC කාමරය|night
-Whole house|මුළු ගෙයම|night
# Extra
-Breakfast|උදේ කෑම
-Extra bed|අමතර ඇඳ|night
-Laundry|ඇඳුම් සේදීම'''),
  Industry('travel', BusinessType.services, 'Rooms, trips and events', 'Travel, tours and tickets', 'Tours, air tickets, visas, safaris', _shop, word: 'Trips', units: ['each', 'person', 'day', 'trip'], bill: [_bRoute, _bFrom, _bUntil, _bPeople, _bPassport], on: {'orders'}, off: {'stock'}, items: '''
# Trips
-Day tour|දවසේ චාරිකාව|person
-Round tour|වටේ චාරිකාව|person
-Safari|සෆාරි|person
-Boat trip|බෝට්ටු චාරිකාව|person
# Papers
-Air ticket|ගුවන් ටිකට්
-Visa work|වීසා වැඩ
-Guide for a day|මඟ පෙන්වන්නා දවසකට|day'''),
  Industry('hall', BusinessType.services, 'Rooms, trips and events', 'Wedding hall and events', 'Halls, decorations, planning', _shop, units: ['each', 'person', 'hour', 'day'], bill: [_bEvent, _bDay, _bPeople, _bDeposit], on: {'orders'}, off: {'stock'}, items: '''
# Hall
-Hall for a day|ශාලාව දවසකට|day
-Food for each person|එක්කෙනෙකුට කෑම|person
# Decorations
-Poruwa|පෝරුව
-Flower decorations|මල් සැරසිලි
-Balloon decorations|බැලුම් සැරසිලි
-Table and chair cover|මේස පුටු කවර'''),
  Industry('hiregoods', BusinessType.services, 'Rooms, trips and events', 'Hire of tents, chairs and sounds', 'Tents, chairs, sounds, tools', _shop, units: ['each', 'day', 'set'], bill: [_bEvent, _bFrom, _bUntil, _bWhere, _bDeposit], on: {'orders', 'stock'}, low: 0, items: '''
# Hire
-Tent|කූඩාරම|day
-Plastic chair|ප්ලාස්ටික් පුටුව|day
-Table|මේසය|day
-Sound set|සවුන්ඩ් සෙට්|day
-Lights|ලයිට්|day
-Generator|ජෙනරේටරය|day
-Concrete mixer|කොන්ක්‍රීට් මික්සරය|day'''),
  Industry('band', BusinessType.services, 'Rooms, trips and events', 'Music, DJ and dancing', 'Bands, DJs, drummers, dancers', _shop, units: ['each', 'hour', 'day'], bill: [_bEvent, _bDay, _bWhere, _bReady], on: {'orders'}, off: {'stock'}, items: '''
# Events
-Band for an event|උත්සවයට සංගීත කණ්ඩායම
-DJ|DJ
-Traditional drummers|බෙර වාදකයෝ
-Dancing group|නැටුම් කණ්ඩායම
-Announcer|නිවේදකයා'''),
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
  Industry('onlineshop', BusinessType.home, 'Work from home', 'Online shop', 'Sell on Facebook, WhatsApp, TikTok', _shop, units: ['each', 'set', 'pack'], details: [_size, _colour, _brand], bill: [_bSite, _bCourier], low: 3, items: '''
# Popular things
Dress|ගවුම
T-shirt|ටී ෂර්ට්
Handbag|අත් බෑගය
Phone cover|ෆෝන් කවරය
Make-up set|මේකප් කට්ටලය|set
Kitchen tool|කුස්සියේ බඩු'''),
  Industry('homeTeach', BusinessType.home, 'Work from home', 'Teaching at home', 'Tuition, music, sewing classes', _shop, word: 'Classes', units: ['month', 'class', 'hour', 'each'], bill: [_bStudent, _bMonth], off: {'stock'}, items: '''
# Classes
-Monthly class|මාසික පන්තිය|month
-One class|එක් පන්තියක්|class
-Online class|ඔන්ලයින් පන්තිය|month
-Notes (book)|නිබන්ධන පොත'''),
  Industry('homeBeauty', BusinessType.home, 'Work from home', 'Beauty work from home', 'Mehendi, bridal, hair, nails', _shop, units: ['each', 'hour'], details: [_time], bill: [_bEvent, _bDay, _bWhere], off: {'stock'}, items: '''
# Work
-Mehendi|මෙහෙන්දි
-Bridal dressing|මනාලිය හැඩ ගැන්වීම
-Hair cut|කොණ්ඩය කැපීම
-Facial|ෆේෂල්
-Nail art|නේල් ආට්'''),
  Industry('homeGarden', BusinessType.home, 'Work from home', 'Home garden, eggs and pets', 'Vegetables, eggs, plants, mushrooms', _shop, units: ['each', 'kg', 'bunch', 'pack'], details: [bestBefore], bill: [_bSite], freshDays: 2, low: 5, items: '''
# From the garden
Eggs|බිත්තර
Vegetables|එළවළු|kg
Mushrooms|හතු|pack
Plant|පැළය
Curd|මී කිරි
Honey|මී පැණි'''),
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
  Industry('noodles', BusinessType.manufacturer, 'Food', 'Noodles, papadam and dry food', 'Papadam, string hopper flour, soya', _supply, units: ['pack', 'kg', 'box'], details: [_weight, bestBefore, _batch], bill: [_bPo], freshDays: 30, low: 20, planDays: 14, items: '''
# Dry food
Papadam|පපඩම්|pack
Noodles|නූඩ්ල්ස්|pack
Soya meat|සෝයා මීට්|pack
Hopper flour|ආප්ප පිටි|pack
Dried jak fruit|වියළි කොස්|pack
~Flour|පිටි|kg'''),
  Industry('honey', BusinessType.manufacturer, 'Food', 'Honey, treacle and jaggery', 'Bee honey, kithul treacle', _supply, units: ['bottle', 'kg', 'L', 'each'], details: [_weight, _grade, bestBefore], freshDays: 60, low: 10, planDays: 14, items: '''
# Sweet things
Bee honey|මී පැණි|bottle
Kithul treacle|කිතුල් පැණි|bottle
Coconut treacle|පොල් පැණි|bottle
Kithul jaggery|කිතුල් හකුරු|kg
~Empty bottles|හිස් බෝතල්'''),
  Industry('readymix', BusinessType.manufacturer, 'Food', 'Sambol, curry and ready to cook', 'Seeni sambol, cut vegetables', _supply, units: ['pack', 'bottle', 'kg'], details: [_weight, bestBefore, _batch], bill: [_bCrates], freshDays: 3, low: 10, planDays: 3, items: '''
# Ready to eat
Seeni sambol|සීනි සම්බෝල|bottle
Katta sambol|කට්ට සම්බෝල|bottle
Ambul thiyal|ඇඹුල් තියල්|pack
# Ready to cook
Cut vegetables|කපපු එළවළු|pack
Scraped coconut|ගාපු පොල්|pack
Polos|පොලොස්|pack'''),
  Industry('sugarsalt', BusinessType.manufacturer, 'Food', 'Sugar, salt, dhal and oil', 'Big bags for shops', _supply, units: ['kg', 'bag', 'L'], details: [_grade, _weight, _batch], bill: [_bLorry, _bDriver], off: {'production'}, low: 100, planDays: 10, items: '''
# Big bags
Sugar|සීනි|kg
Salt|ලුණු|kg
Dhal|පරිප්පු|kg
Gram|කඩල|kg
Big onions|ලොකු ලූනු|kg
Cooking oil|පිසින තෙල්|L'''),
  Industry('bakingthings', BusinessType.manufacturer, 'Food', 'Baking things', 'Icing, moulds, flavours, boxes', _supply, units: ['each', 'kg', 'pack', 'box', 'bottle'], details: [_flavour, _weight, bestBefore], freshDays: 60, low: 10, planDays: 14, items: '''
# Baking
Icing sugar|අයිසිං සීනි|kg
Cooking chocolate|කුකින් චොකලට්|kg
Butter|බටර්|kg
Essence|එසන්ස්|bottle
Cake box|කේක් පෙට්ටිය
Cake board|කේක් බෝඩ්'''),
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
  Industry('betel', BusinessType.manufacturer, 'Farm and sea', 'Betel, arecanut and tobacco leaf', 'For shops and stalls', _supply, units: ['bunch', 'kg', 'each', 'pack'], details: [_grade], bill: [_bLorry], low: 20, planDays: 2, items: '''
# Leaves
Betel leaves|බුලත් කොළ|bunch
Arecanut|පුවක්|kg
Tobacco leaf|දුම්කොළ|kg
Lime (chunam)|හුණු|pack'''),
  Industry('mushroom', BusinessType.manufacturer, 'Farm and sea', 'Mushrooms', 'Fresh mushrooms and seed bags', _supply, units: ['pack', 'kg', 'bag'], details: [_weight, bestBefore], bill: [_bCrates], freshDays: 2, low: 10, planDays: 2, items: '''
# Mushrooms
Oyster mushrooms|ඔයිස්ටර් හතු|pack
Button mushrooms|බොත්තම් හතු|pack
Dried mushrooms|වියළි හතු|pack
Mushroom seed bag|හතු බීජ බෑගය|bag
~Sawdust|ලී කුඩු|bag'''),
  Industry('seeds', BusinessType.manufacturer, 'Farm and sea', 'Seeds, fertiliser and farm tools', 'For farm shops and farmers', _supply, units: ['kg', 'pack', 'bag', 'each'], details: [_weight, bestBefore, _batch], bill: [_bLorry], freshDays: 60, low: 20, planDays: 14, items: '''
# Farm
Paddy seed|බිත්තර වී|kg
Vegetable seeds|එළවළු බීජ|pack
Fertiliser|පොහොර|bag
Compost|කොම්පෝස්ට්|bag
Mammoty|උදැල්ල'''),
  Industry('livestock', BusinessType.manufacturer, 'Farm and sea', 'Live animals', 'Chicks, goats, cows, pigs, fish', _supply, units: ['each', 'kg', 'pair'], details: [_breed, _petAge, _vaccine], bill: [_bLorry, _bNic], low: 10, items: '''
# Animals
Chicks|කුකුල් පැටව්
Laying hen|බිත්තර දාන කිකිළිය
Goat|එළුවා
Cow|එළදෙන
Pig|ඌරා
Fish babies|මාළු පැටව්'''),
  Industry('coirexport', BusinessType.manufacturer, 'Farm and sea', 'Things to send abroad', 'Coir, spices, tea, dried fruit', _supply, units: ['kg', 'box', 'bag', 'each', 'L'], details: [_grade, _weight, _batch, bestBefore], bill: [_bPo, _bContainer, _bCountry], freshDays: 60, low: 50, planDays: 30, items: '''
# To send abroad
Cinnamon sticks|කුරුඳු පොතු|kg
Pepper|ගම්මිරිස්|kg
Coir blocks|කොහු බත් කුට්ටි
Dried mango|වියළි අඹ|kg
Virgin coconut oil|වර්ජින් පොල් තෙල්|L'''),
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
  Industry('bedlinen', BusinessType.manufacturer, 'Clothes and fashion', 'Curtains, sheets and mattresses', 'Bed sheets, pillows, towels', _supply, units: ['each', 'set', 'm', 'dozen'], details: [_measure, _colour, _material], bill: [_bPo], low: 10, planDays: 30, items: '''
# For beds
Bed sheet|ඇඳ ඇතිරිල්ල
Pillow|කොට්ටය
Mattress|මෙට්ටය
# Other
Towel|තුවාය
Curtain|තිරය
~Cloth|රෙදි|m
~Sponge|ස්පොන්ජ්'''),
  Industry('sewingthings', BusinessType.manufacturer, 'Clothes and fashion', 'Thread, buttons and lace', 'For tailors and garments', _supply, units: ['each', 'roll', 'pack', 'm', 'dozen'], details: [_colour, _size], bill: [_bPo], low: 20, planDays: 30, items: '''
# Sewing things
Thread|නූල්|roll
Buttons|බොත්තම්|pack
Zip|සිප් එක
Lace|රේන්ද|m
Elastic|ඉලාස්ටික්|m
Needles|ඉඳිකටු|pack'''),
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
  Industry('timber', BusinessType.manufacturer, 'Home and building', 'Timber and boards', 'Planks, plywood, poles', _supply, units: ['each', 'cube', 'm', 'sq ft'], details: [_material, _measure, _grade], bill: [_bSite, _bLorry, _bPermit], low: 20, planDays: 14, items: '''
# Timber
Teak plank|තේක්ක ලෑල්ල
Mahogany plank|මැහෝගනී ලෑල්ල
Rubber wood|රබර් ලී|cube
Plywood board|ප්ලයිවුඩ් බෝඩ්
Rafter|පරාලය'''),
  Industry('roofing', BusinessType.manufacturer, 'Home and building', 'Roofing, steel and pipes', 'Roof sheets, steel bars, PVC', _supply, units: ['each', 'm', 'kg', 'sq ft'], details: [_measure, _thick, _colour], bill: [_bSite, _bLorry, _bDriver], low: 20, planDays: 14, items: '''
# Roof
Roofing sheet|වහල තහඩුව
Roof tile|උළු කැටය
Gutter|පීල්ල|m
# Steel and pipes
Steel bar|යකඩ කම්බි
Box bar|බොක්ස් බාර්
PVC pipe|PVC බටය'''),
  Industry('tiles', BusinessType.manufacturer, 'Home and building', 'Tiles, glass and bathroom', 'Tiles, granite, glass, basins', _supply, units: ['box', 'each', 'sq ft', 'set'], details: [_measure, _colour, _grade], bill: [_bSite, _bLorry], low: 20, planDays: 30, items: '''
# Tiles and stone
Floor tile|බිම ටයිල්|box
Wall tile|බිත්ති ටයිල්|box
Granite|ග්‍රැනයිට්|sq ft
Glass|වීදුරු|sq ft
# Bathroom
Toilet set|වැසිකිළි කට්ටලය|set
Wash basin|බේසම'''),
  Industry('pantry', BusinessType.manufacturer, 'Home and building', 'Kitchen pantries and ceilings', 'Pantries, ceilings, partitions', _supply, units: ['sq ft', 'each'], details: [_material, _measure, _colour], bill: [_bWhere, _bMeasure, _bReady], off: {'stock'}, items: '''
# Work
-Pantry cupboard|පැන්ට්‍රි කබඩ්|sq ft
-Ceiling|සිවිලිම|sq ft
-Partition|පාටිෂන්|sq ft
-Wardrobe|ඇඳුම් අල්මාරිය|sq ft'''),
  Industry('solar', BusinessType.manufacturer, 'Home and building', 'Solar panels and batteries', 'Panels, inverters, solar lights', _supply, units: ['each', 'set'], details: [_brand, _watts, _warranty, _serial], bill: [_bSite, _bReady, _serial], off: {'production'}, low: 2, planDays: 30, items: '''
# Solar
Solar panel|සූර්ය පැනලය
Inverter|ඉන්වර්ටරය
Battery|බැටරි
Solar light|සූර්ය ලයිට්
Solar water heater|සූර්ය උණු වතුර පද්ධතිය
-Fixing work|සවි කිරීම'''),
  Industry('parts', BusinessType.manufacturer, 'Vehicles and machines', 'Vehicle parts and tyres', 'Parts, tyres, batteries', _supply, units: ['each', 'set', 'box'], details: [_brand, _fits, _serial, _warranty], bill: [_bPo], low: 4, planDays: 30, items: '''
# Parts
Brake pads|බ්‍රේක් පෑඩ්|set
Filters|ෆිල්ටර්
Tyre|ටයර්
Rebuilt tyre|රීබිල්ට් ටයර්
Battery|බැටරි
Seat cover|සීට් කවර|set'''),
  Industry('vehicleimport', BusinessType.manufacturer, 'Vehicles and machines', 'Vehicles', 'Imported cars, vans, lorries, bikes', _supply, word: 'Vehicles', details: [_year, _chassis, _engine, _reg, _kmDone, _fuel, _gear, _colour, _auction], bill: [_bNic, _reg, _chassis, _engine, _bLease, _bGiven], off: {'production'}, low: 0, single: true, items: '''
# Cars and vans
Toyota Aqua|ටොයෝටා ඇක්වා
Toyota Raize|ටොයෝටා රයිස්
Suzuki Wagon R|සුසුකි වැගන් ආර්
Honda Vezel|හොන්ඩා වෙසල්
Toyota HiAce van|ටොයෝටා හයිඒස් වෑන්
# Others
Lorry|ලොරිය
Motorbike|මෝටර් බයික්
Three wheeler|ත්‍රීවීල්
Electric car|විදුලි කාර්'''),
  Industry('machines', BusinessType.manufacturer, 'Vehicles and machines', 'Tractors and machines', 'Tractors, generators, water pumps', _supply, details: [_brand, _model, _serial, _warranty, _condition], bill: [_bSite, _bNic, _bLease], off: {'production'}, low: 0, single: true, items: '''
# Farm
Tractor|ට්‍රැක්ටරය
Hand tractor|අත් ට්‍රැක්ටරය
Water pump|වතුර පොම්පය
Grass cutter|තණකොළ කපනය
# Factory
Generator|ජෙනරේටරය
Sewing machine|මැහුම් මැෂිම
Packing machine|ඇසුරුම් යන්ත්‍රය'''),
  Industry('bodybuild', BusinessType.manufacturer, 'Vehicles and machines', 'Lorry bodies, trailers and boats', 'Made to order', _supply, details: [_measure, _material, _colour], bill: [_bVehicle, _bDesign, _bReady], off: {'stock'}, low: 0, single: true, items: '''
# Made to order
-Lorry body|ලොරි බොඩිය
-Trailer|ට්‍රේලරය
-Fishing boat|ධීවර බෝට්ටුව
-Three wheeler hood|ත්‍රීවීල් හුඩ් එක
-Seat covers|සීට් කවර'''),
  Industry('oils', BusinessType.manufacturer, 'Vehicles and machines', 'Engine oil and car care', 'Oils, grease, polish, coolant', _supply, units: ['L', 'can', 'box', 'each'], details: [_brand, _grade, _weight], bill: [_bPo, _bLorry], low: 20, planDays: 14, items: '''
# Oil
Engine oil|එන්ජින් ඔයිල්|L
Brake oil|බ්‍රේක් ඔයිල්|can
Grease|ග්‍රීස්|can
Coolant|කූලන්ට්|L
# Care
Car polish|කාර් පොලිෂ්|can
Car shampoo|කාර් ෂැම්පු|L'''),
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
  Industry('medical', BusinessType.manufacturer, 'Health, paper and more', 'Medicine and hospital goods', 'For pharmacies and clinics', _supply, units: ['box', 'pack', 'bottle', 'each'], details: [_strength, bestBefore, _batch], bill: [_bPo], off: {'production'}, freshDays: 120, low: 20, planDays: 30, items: '''
# Medicine
Tablets|පෙති|box
Syrup|සිරප්|bottle
# Hospital goods
Gloves|අත් ආවරණ|box
Face masks|මුඛ ආවරණ|box
Bandage|වෙළුම් පටි|pack
Syringes|සිරින්ජ්|box'''),
  Industry('babypaper', BusinessType.manufacturer, 'Health, paper and more', 'Tissue, nappies and pads', 'Tissue, toilet rolls, baby things', _supply, units: ['pack', 'box', 'roll'], details: [_size, _packSize, _batch], bill: [_bPo, _bLorry], low: 20, planDays: 14, items: '''
# Paper
Tissue|ටිෂූ|pack
Toilet roll|ටොයිලට් රෝල්|roll
Serviettes|සර්වියට්|pack
# Care
Nappies|නැපි|pack
Sanitary pads|සනීපාරක්ෂක තුවා|pack'''),
  Industry('computersupply', BusinessType.manufacturer, 'Health, paper and more', 'Phones and computers', 'For phone and computer shops', _supply, units: ['each', 'box'], details: [_brand, _model, _colour, _warranty, _serial], bill: [_bPo, _serial], off: {'production'}, low: 5, planDays: 30, items: '''
# Phones
Smartphone|ස්මාට් ෆෝන්
Button phone|බටන් ෆෝන්
Earphones|ඉයර්ෆෝන්
Power bank|පවර් බෑන්ක්
# Computers
Laptop|ලැප්ටොප්
Printer|ප්‍රින්ටරය
Ink|තීන්ත'''),
  Industry('kitchenelectric', BusinessType.manufacturer, 'Health, paper and more', 'Fridges, TVs and home electric', 'For electric goods shops', _supply, units: ['each', 'box'], details: [_brand, _model, _warranty, _serial], bill: [_bPo, _bLorry], off: {'production'}, low: 2, planDays: 30, items: '''
# Bigger things
Fridge|ශීතකරණය
TV|TV
Washing machine|රෙදි සෝදන යන්ත්‍රය
# Others
Rice cooker|රයිස් කුකර්
Fan|ෆෑන් එක
Iron|ඉස්තිරික්කය
Blender|බ්ලෙන්ඩරය'''),
  Industry('sportsupply', BusinessType.manufacturer, 'Health, paper and more', 'Sports goods and trophies', 'Bats, balls, medals, team shirts', _supply, units: ['each', 'set', 'dozen'], details: [_size, _brand, _colour], bill: [_bDesign, _bReady], low: 5, planDays: 30, items: '''
# Sports
Cricket bat|ක්‍රිකට් පිත්ත
Ball|බෝලය
Team shirt|කණ්ඩායම් ටී ෂර්ට්
# Prizes
Trophy|කුසලානය
Medal|පදක්කම
Shield|පලිහ'''),
  Industry('signs', BusinessType.manufacturer, 'Health, paper and more', 'Name boards and signs', 'Light boards, stickers, rubber stamps', _supply, units: ['each', 'sq ft'], details: [_measure, _material], bill: [_bDesign, _bWhere, _bReady], off: {'stock'}, items: '''
# Signs
-Name board|නාම පුවරුව|sq ft
-Light board|ලයිට් බෝඩ්|sq ft
-Sticker|ස්ටිකර්|sq ft
-Rubber stamp|රබර් මුද්‍රාව
-Plastic number plate|අංක තහඩුව'''),
  Industry('giftsupply', BusinessType.manufacturer, 'Health, paper and more', 'Gifts, frames and party things', 'Mugs, frames, balloons, cards', _supply, units: ['each', 'pack', 'box', 'dozen'], details: [_colour, _size], bill: [_bDesign, _bPo], low: 10, planDays: 30, items: '''
# Gifts
Printed mug|ප්‍රින්ට් කළ මග්
Photo frame|පින්තූර රාමුව
Key tag|යතුරු රඳවනය
# Party
Balloons|බැලුම්|pack
Wedding card|මංගල පත්‍රය
Cake box|කේක් පෙට්ටිය'''),
  Industry('scrap', BusinessType.manufacturer, 'Health, paper and more', 'Scrap and recycling', 'Iron, plastic, paper, bottles', _supply, units: ['kg', 'each', 'load'], details: [_grade], bill: [_bLorry, _bDriver], off: {'production'}, low: 0, items: '''
# Scrap
Iron|යකඩ|kg
Copper|තඹ|kg
Aluminium|ඇලුමිනියම්|kg
Plastic|ප්ලාස්ටික්|kg
Paper and cardboard|කඩදාසි සහ කාඩ්බෝඩ්|kg
Empty bottles|හිස් බෝතල්'''),
  Industry('other', BusinessType.retail, 'Anything else', 'Something else', 'Any other shop or work', _shop, units: ['each', 'kg', 'L', 'm', 'pack', 'box', 'set', 'hour']),
  Industry('makeOther', BusinessType.manufacturer, 'Anything else', 'Something else', 'Any other product', _supply, units: ['each', 'kg', 'L', 'm', 'pack', 'box', 'dozen', 'bag', 'set']),
];
