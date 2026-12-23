/**
 * Multi-domain training & evaluation dataset for Notee Cue's local ML extractor.
 * Modeled on Kaggle / public document benchmarks:
 * - Travel Tickets (Bus, Train, Flight)
 * - CORD / SROIE Retail Receipts & Tax Invoices
 * - RVL-CDIP Memos, Emails, Purchase Orders & General Docs
 * - Meetings, Appointments, Utility Bills & Checklists
 */

export const DOC_CATEGORIES = [
  'bus',
  'train',
  'flight',
  'hotel',
  'event',
  'meeting',
  'invoice',
  'receipt',
  'bill',
  'shopping',
  'medical',
  'legal',
  'academic',
  'shipping',
  'banking',
  'general',
];

export const DOC_TRAINING_DATA = [
  // ======================== BUS (12 samples) ========================
  {
    label: 'bus',
    text: 'Baneshwari Tours And Travels A/C Sleeper (2+1) Rs. 630.0 Ticket Price Pune Kharadi Bypass Boarding Point Shirpur Dropping Point Passenger Details Seat no Jayesh C Pune-Shirpur PNR No: 124688 Journey Date and Time 10/12/2026, 07:50 PM redBus',
  },
  {
    label: 'bus',
    text: 'redBus e-Ticket VRL Travels Volvo Multi-Axle Sleeper Bangalore to Hyderabad Boarding Point Majestic Bus Stand 10:30 PM Seat No: L4 PNR: RB8849201 Fare Rs 1250',
  },
  {
    label: 'bus',
    text: 'AbhiBus Ticket Confirmation MSRTC Shivneri AC Seater Pune Swargate to Dadar Mumbai Departure 06:15 AM Seat 14W Ticket No AB772190 Total Fare INR 515',
  },
  {
    label: 'bus',
    text: 'KSRTC Airavat Club Class Bus Ticket Mysore to Bengaluru Satellite Bus Stand 08:45 AM Seat 22 PNR KSR991204 Amount Rs 420',
  },
  {
    label: 'bus',
    text: 'FlixBus Booking Confirmation Berlin ZOB to Munich Central Bus Station Departure 14:20 Platform 12 Seat 8A Booking #30918472 EUR 24.99',
  },
  {
    label: 'bus',
    text: 'Zingbus AC Sleeper Ticket Delhi Kashmiri Gate to Manali Boarding 09:15 PM Seat U7 PNR ZB441092 Price Rs 1199',
  },
  {
    label: 'bus',
    text: 'IntrCity SmartBus Ticket Lucknow to Delhi Anand Vihar Boarding Point Alambagh 11:00 PM Seat 5L PNR IC66231 Fare Rs 890',
  },
  {
    label: 'bus',
    text: 'Greyhound Bus Ticket New York Port Authority to Boston South Station Gate 42 Seat 11B Departs 07:30 AM Confirmation #GH88210 $38.00',
  },
  {
    label: 'bus',
    text: 'Orange Tours and Travels Bus e-Ticket Hyderabad Miyapur to Vijayawada Benz Circle Boarding 11:15 PM Seat U4 PNR OR77120 Rs 950',
  },
  {
    label: 'bus',
    text: 'SRS Travels Non-AC Sleeper Bus Bengaluru Kalasipalya to Chennai Koyambedu Departure 10:45 PM Seat L12 Ticket No SRS55812 Fare INR 780',
  },
  {
    label: 'bus',
    text: 'Neeta Travels Volvo Bus Pune Wakad to Goa Mapusa Boarding Point 09:30 PM Seat 9A PNR NT44210 Total Rs 1100',
  },
  {
    label: 'bus',
    text: 'Megabus Reservation London Victoria Coach Station to Manchester Shudehill Interchange Coach Bay 5 Seat 18 Departs 13:10 Ref MB99210 GBP 19.50',
  },

  // ======================== TRAIN (10 samples) ========================
  {
    label: 'train',
    text: 'IRCTC e-Ticketing Service Electronic Reservation Slip Train No 12951 MUMBAI RAJDHANI PNR No: 4521890412 From MMCT Mumbai Central To NDLS New Delhi Departure 17:00 Coach B4 Seat 36 LB Fare Rs 2895',
  },
  {
    label: 'train',
    text: 'Indian Railways Vande Bharat Express 20901 Mumbai Central to Gandhinagar Cap PNR 8234910221 Coach C7 Seat 44 Window Dep 06:00 AM Platform 4',
  },
  {
    label: 'train',
    text: 'Train 12123 Deccan Queen Pune Jn to CSMT Mumbai PNR 2341987654 Coach D2 Seat 18 Departs 07:15 AM Ticket Fare Rs 105',
  },
  {
    label: 'train',
    text: 'Shatabdi Express 12002 New Delhi to Bhopal Jn Coach EC1 Seat 12 PNR 6123904511 Departure 06:00 AM Platform 1',
  },
  {
    label: 'train',
    text: 'Amtrak Northeast Regional Train 174 Washington Union Station to New York Penn Station Car 3 Seat 14F Track 18 Departure 09:05 AM Res #99102A',
  },
  {
    label: 'train',
    text: 'Eurostar e-Ticket London St Pancras International to Paris Gare du Nord Coach 9 Seat 61 Train 9014 Departs 10:31 Booking Ref ES7721K',
  },
  {
    label: 'train',
    text: 'IRCTC Ticket 12627 Karnataka Express KSR Bengaluru to New Delhi Coach B2 Berth 24 SU PNR 4118920341 Dep 19:20',
  },
  {
    label: 'train',
    text: 'Duronto Express 12262 Howrah Jn to CSMT Mumbai PNR 6612093412 Coach A1 Berth 11 SL Departure 08:20 AM Fare Rs 3450',
  },
  {
    label: 'train',
    text: 'Deutsche Bahn ICE 512 Munich Hbf to Frankfurt Flughafen Fernbf Platform 14 Coach 24 Seat 82 Departs 11:28 Booking Code DB8819K',
  },
  {
    label: 'train',
    text: 'Tejas Express 22119 CSMT Mumbai to Karmali Goa PNR 8901234511 Coach E1 Seat 7 Departure 05:50 AM Platform 16',
  },

  // ======================== FLIGHT (10 samples) ========================
  {
    label: 'flight',
    text: 'IndiGo Boarding Pass Flight 6E 2041 DEL New Delhi T3 to BOM Mumbai T2 Departure 08:15 AM Boarding Gate 24B Seat 12A PNR X9K4LP Fare Rs 5420',
  },
  {
    label: 'flight',
    text: 'Air India e-Ticket Itinerary Flight AI 865 BOM to BLR Terminal 2 Gate A14 Seat 18F PNR 7HQ2MN Departure 14:40 Baggage 15kg',
  },
  {
    label: 'flight',
    text: 'Vistara Flight UK 955 DEL to BOM Terminal 3 Gate 19 Seat 6C PNR V9M2KP Boarding 17:30 Departure 18:10',
  },
  {
    label: 'flight',
    text: 'Emirates Flight EK 501 BOM Mumbai to DXB Dubai Terminal 3 Gate B12 Seat 34K Booking Ref E8K2PL Departure 04:30 AM',
  },
  {
    label: 'flight',
    text: 'Delta Air Lines Flight DL 402 JFK New York to LAX Los Angeles Terminal 4 Gate B28 Seat 21A Confirmation H7J9KL Departs 09:45 AM',
  },
  {
    label: 'flight',
    text: 'Akasa Air Flight QP 1120 PNQ Pune to BLR Bengaluru Gate 5 Seat 14D PNR AK91LP Departure 21:15 Fare Rs 4150',
  },
  {
    label: 'flight',
    text: 'Ryanair Boarding Pass Flight FR 1822 STN London Stansted to DUB Dublin Gate 48 Seat 16F Priority Boarding Departs 06:50',
  },
  {
    label: 'flight',
    text: 'SpiceJet e-Ticket Flight SG 401 PNQ Pune to DEL Delhi Terminal 1D Gate 4 Seat 9F PNR SJ7712K Departure 06:40 AM',
  },
  {
    label: 'flight',
    text: 'Lufthansa Flight LH 761 DEL to FRA Frankfurt Terminal 3 Gate A22 Seat 28C Booking Code L9X4QM Departs 03:30 AM',
  },
  {
    label: 'flight',
    text: 'Qatar Airways Boarding Pass QR 579 DEL to DOH Hamad International Gate C11 Seat 15A PNR Q8R2PL Departure 03:55 AM',
  },

  // ======================== HOTEL (8 samples) ========================
  {
    label: 'hotel',
    text: 'Booking.com Hotel Confirmation Taj Lands End Mumbai Check-in 14 Dec 2026 02:00 PM Check-out 16 Dec 2026 11:00 AM Deluxe Room Booking PIN 4821 Total INR 18500',
  },
  {
    label: 'hotel',
    text: 'Airbnb Reservation Confirmed Cozy Studio near Indiranagar Bengaluru Check-in Fri 18 Dec 3:00 PM Checkout Sun 20 Dec 11:00 AM Confirmation Code HM92KX41',
  },
  {
    label: 'hotel',
    text: 'OYO Rooms Booking Confirmed OYO Townhouse Koregaon Park Pune Check-in 12:00 PM Room Classic AC Booking ID OYO772910 Amount Paid Rs 1699',
  },
  {
    label: 'hotel',
    text: 'Marriott Bonvoy Reservation Courtyard Pune Hinjewadi Check-in 15 Jan 15:00 Check-out 17 Jan 12:00 Confirmation #88291042',
  },
  {
    label: 'hotel',
    text: 'Zostel Hostel Booking Goa Anjuna Check-in 20 Dec 01:00 PM Bed in 6-Bed Mixed Dorm Booking Ref ZST4419 Rs 799',
  },
  {
    label: 'hotel',
    text: 'Agoda Hotel Voucher Hyatt Regency Delhi Check-in 22 Dec 14:00 Check-out 24 Dec 12:00 King Room Booking ID AG991827 Total Rs 21400',
  },
  {
    label: 'hotel',
    text: 'MakeMyTrip Stay Confirmation Lemon Tree Premier Jaipur Check-in 05 Jan 02:00 PM Check-out 07 Jan 11:00 AM Room Superior Booking Ref MMT55210',
  },
  {
    label: 'hotel',
    text: 'Hilton Honors Reservation Conrad Bengaluru Check-in 10 Feb 15:00 Check-out 12 Feb 12:00 Executive Suite Confirmation 33490128',
  },

  // ======================== EVENT (8 samples) ========================
  {
    label: 'event',
    text: 'BookMyShow Movie Ticket Pushpa 2 IMAX 3D PVR Icon Phoenix Marketcity Pune Screen 3 Seat J12 J13 Showtime 07:30 PM Booking ID BMS992014 Rs 680',
  },
  {
    label: 'event',
    text: 'Ticketmaster Concert Pass Coldplay Music of the Spheres DY Patil Stadium Mumbai Gate 7 Section E Row 12 Seat 44 Doors 05:00 PM Order #TM88210',
  },
  {
    label: 'event',
    text: 'District by Zomato Event Pass Standup Comedy Live Nehru Memorial Hall Pune 08:00 PM Entry Gate B Seat F8 Price Rs 499',
  },
  {
    label: 'event',
    text: 'IPL Match Ticket Wankhede Stadium Mumbai MI vs CSK Gate 4 Level 2 Stand C Seat 105 Match Starts 07:30 PM',
  },
  {
    label: 'event',
    text: 'Eventbrite Tech Summit Pass React India Conference Goa Main Auditorium Badge ID EB44910 Doors Open 09:00 AM',
  },
  {
    label: 'event',
    text: 'INOX Cinema e-Ticket Interstellar Re-Release Garuda Mall Bengaluru Audi 2 Seat G5 G6 Show 09:15 PM Booking INX77210 Rs 520',
  },
  {
    label: 'event',
    text: 'Sunburn Festival Wristband Pass Vagator Hilltop Goa Entry Gate 2 VIP Deck 04:00 PM Order ID SB99201',
  },
  {
    label: 'event',
    text: 'Comic Con India Entry Pass Nesco Center Goregaon Mumbai Hall 4 Gate A 11:00 AM Pass #CC2026-881',
  },

  // ======================== MEETING (10 samples) ========================
  {
    label: 'meeting',
    text: 'Google Meet Sprint Planning with Backend Team Today 04:00 PM Meeting Link meet.google.com/abc-defg-hij Host Jayesh',
  },
  {
    label: 'meeting',
    text: 'Zoom Call Client Architecture Review Tomorrow 11:30 AM Meeting ID 849 2019 4412 Passcode 928174',
  },
  {
    label: 'meeting',
    text: 'Doctor Appointment Dr Sharma Clinic Dental Checkup 15 Dec 05:30 PM Token 14 MG Road Pune',
  },
  {
    label: 'meeting',
    text: 'Microsoft Teams Interview Technical Round 2 Friday 03:00 PM Room Link teams.microsoft.com',
  },
  {
    label: 'meeting',
    text: 'Standup sync with design team 10:00 AM Conference Room B2 Agenda API review',
  },
  {
    label: 'meeting',
    text: 'Calendar Invite Q4 Product Roadmap Sync Wed 18 Dec 02:30 PM Zoom Meeting ID 912 4401 8821 Organizer Priya',
  },
  {
    label: 'meeting',
    text: 'Hospital OPD Appointment Apollo Clinic Baner Dr Kulkarni Cardiology 20 Dec 10:15 AM Token No 08',
  },
  {
    label: 'meeting',
    text: '1-on-1 Performance Review with Engineering Manager Thursday 05:00 PM Google Meet Room 4A',
  },
  {
    label: 'meeting',
    text: 'Parent Teacher Meeting St Xavier School Room 204 Saturday 09:30 AM Student Roll No 24',
  },
  {
    label: 'meeting',
    text: 'Bank Branch Appointment HDFC FC Road Locker Visit Friday 11:00 AM Reference Token BK112',
  },

  // ======================== INVOICE (12 samples) ========================
  {
    label: 'invoice',
    text: 'TAX INVOICE Invoice No: INV-2026-0842 Invoice Date: 12/12/2026 Bill To: GetFly Technologies Pune GSTIN 27AABCU9603R1ZM Subtotal Rs 25000 CGST 9% SGST 9% Total Amount Rs 29500 Due Date 27/12/2026',
  },
  {
    label: 'invoice',
    text: 'PURCHASE ORDER PO Number: PO-99210 Supplier: Apex Industrial Components Qty 50 Unit Price $42.00 Total Order Value $2100.00 Payment Terms Net 30',
  },
  {
    label: 'invoice',
    text: 'Amazon Web Services Monthly Invoice Invoice #184920311 Account ID 8821903412 Billing Period Dec 1 - Dec 31 Total Amount Due $42.50 Due Date 03 Jan 2027',
  },
  {
    label: 'invoice',
    text: 'FREELANCE SERVICE INVOICE Invoice #FL-109 Client: Acme Corp Services: UI/UX Design & Flutter App Development Amount Due: INR 45000 Bank NEFT Due 30 Dec 2026',
  },
  {
    label: 'invoice',
    text: 'COMMERCIAL INVOICE Shipper: Global Trade Logistics Consignee: Metro Retail Pvt Ltd Invoice No CI-44021 Freight Charges $320 Total Invoice Value $1840.00',
  },
  {
    label: 'invoice',
    text: 'Zoho Books Tax Invoice INV-00412 Issued by PixelCraft Studio Bill To: Horizon Labs GST 18% Grand Total Rs 17700 Payment Due 28 Dec',
  },
  {
    label: 'invoice',
    text: 'SaaS Subscription Invoice Stripe Receipt #2891-4402 Plan: Pro Monthly Billed to jayesh@example.com Amount Paid $20.00 Next Billing Date 15 Jan 2027',
  },
  {
    label: 'invoice',
    text: 'PROFORMA INVOICE Ref PI-7721 Vendor: TechSupply India Item: Dell Latitude 5440 Qty 2 Unit Rs 62000 Total Rs 124000 Valid Until 31 Dec 2026',
  },
  {
    label: 'invoice',
    text: 'Google Cloud Billing Invoice Invoice Number 4920184712 Project: notee-prod Total Charges $18.75 Auto-debit on 02 Jan 2027',
  },
  {
    label: 'invoice',
    text: 'Medical Lab Invoice Metropolis Healthcare Patient: Jayesh Bill No MH-88210 Tests: CBC Lipid Profile Total Amount Rs 1450 Paid',
  },
  {
    label: 'invoice',
    text: 'Courier Shipping Invoice BlueDart Waybill #771209381 Invoice Date 19 Dec 2026 Weight 2.4kg Charges Rs 380',
  },
  {
    label: 'invoice',
    text: 'Figma Organization Annual Invoice INV-99201 Seats 5 Total $720.00 Status Open Due Date 10 Jan 2027',
  },

  // ======================== RECEIPT (10 samples) ========================
  {
    label: 'receipt',
    text: 'DMART AVENUE SUPERMARTS LTD Store #104 Pune Tax Invoice Receipt Bill No 449102 Date 18/12/2026 Amul Milk 60.00 Brown Bread 45.00 Basmati Rice 340.00 Total Qty 3 Net Payable Rs 445.00 Paid via UPI',
  },
  {
    label: 'receipt',
    text: 'STARBUCKS COFFEE Store #2281 Koregaon Park Receipt #SB9912 Iced Americano 295.00 Croissant 240.00 CGST 26.75 SGST 26.75 Grand Total Rs 588.50',
  },
  {
    label: 'receipt',
    text: 'WALMART SUPERCENTER #1492 Receipt #8821094 Milk 3.49 Eggs 4.29 Apples 5.10 Subtotal 12.88 Tax 0.90 Total $13.78 VISA **** 4421',
  },
  {
    label: 'receipt',
    text: 'APOLLO PHARMACY Retail Cash Memo Bill No AP-772190 Dolo 650 32.00 Vitamin C 120.00 Bandage 45.00 Total Amount Rs 197.00',
  },
  {
    label: 'receipt',
    text: 'RELIANCE SMART BAZAAR POS Receipt #RS99102 Olive Oil 699.00 Oats 199.00 Paneer 95.00 Discount 50.00 Total Paid Rs 943.00',
  },
  {
    label: 'receipt',
    text: 'DECATHLON SPORTS INDIA Receipt #DC55120 Running Shoes 1999.00 Socks 299.00 Total MRP Rs 2298.00 Paid Card',
  },
  {
    label: 'receipt',
    text: 'SWIGGY INSTAMART Order Receipt Order #192837465 Delivered 18 mins Items 6 Handling Fee 5.00 Total Paid Rs 612.00',
  },
  {
    label: 'receipt',
    text: 'ZOMATO FOOD ORDER RECEIPT Restaurant: Behrouz Biryani Order ID ZM882910 Chicken Biryani 389.00 Packaging 25.00 Total Paid Rs 414.00',
  },
  {
    label: 'receipt',
    text: 'SHELL PETROL PUMP Fuel Receipt Nozzle 4 Petrol 10.50 Ltr Rate 104.20 Total Amount Rs 1094.10 Vehicle MH12AB1234',
  },
  {
    label: 'receipt',
    text: 'MCDONALDS INDIA Cash Receipt Order #412 McVeggie Meal 219.00 McFlurry 109.00 GST 16.40 Total Rs 344.40',
  },

  // ======================== BILL (10 samples) ========================
  {
    label: 'bill',
    text: 'MSEDCL Electricity Bill Due Date 25 Dec 2026 Amount Payable Rs 1840 Consumer No 170029384712',
  },
  {
    label: 'bill',
    text: 'Jio Fiber Postpaid Invoice Due 18 Dec Amount Rs 824 Plan 100Mbps Account 2991029384',
  },
  {
    label: 'bill',
    text: 'HDFC Credit Card Statement Due Date 02 Jan 2027 Total Due Rs 12450 Minimum Due Rs 625',
  },
  {
    label: 'bill',
    text: 'Rent Payment Reminder Flat 402 Skyview Apartments Due 05 Jan Amount Rs 16500 UPI pay',
  },
  {
    label: 'bill',
    text: 'Airtel Black Postpaid Bill Due Date 28 Dec 2026 Total Payable Rs 1179 Account No 7001928374',
  },
  {
    label: 'bill',
    text: 'MNGL Piped Gas Bill Consumer 44019283 Due Date 30 Dec 2026 Amount Rs 540',
  },
  {
    label: 'bill',
    text: 'ICICI Amazon Pay Credit Card Bill Statement Date 15 Dec Total Due Rs 8920 Due Date 04 Jan 2027',
  },
  {
    label: 'bill',
    text: 'Society Maintenance Bill Wing B Flat 304 Due 10 Jan 2027 Amount Rs 3200',
  },
  {
    label: 'bill',
    text: 'Tata Power Electricity Bill Account 990182736 Due 29 Dec 2026 Net Payable Rs 2410',
  },
  {
    label: 'bill',
    text: 'ACT Fibernet Monthly Broadband Bill Due 22 Dec Amount Rs 1049 User ID 10293847',
  },

  // ======================== SHOPPING (10 samples) ========================
  {
    label: 'shopping',
    text: 'Grocery Shopping List Milk Bread Eggs Butter Coffee Beans Tomatoes Onions Rice 5kg',
  },
  {
    label: 'shopping',
    text: 'Buy laptop charger USB-C 65W, HDMI cable, AA batteries, thermal paste from electronics store',
  },
  {
    label: 'shopping',
    text: 'Pharmacy pickup Paracetamol 500mg, Vitamin D3, Bandages, Cough Syrup',
  },
  {
    label: 'shopping',
    text: 'Supermarket items paneer, curd, oats, almonds, olive oil, dish soap',
  },
  {
    label: 'shopping',
    text: 'Weekend trip packing checklist: passport, power bank, USB-C cable, sunglasses, rain jacket, earbuds',
  },
  {
    label: 'shopping',
    text: 'Hardware store list: extension board, masking tape, 9V battery, soldering wire, zip ties',
  },
  {
    label: 'shopping',
    text: 'Stationery shopping: A4 notebook, black gel pens, sticky notes, highlighter, folder',
  },
  {
    label: 'shopping',
    text: 'Fruit market list: bananas, apples, pomegranate, oranges, watermelon, lemons',
  },
  {
    label: 'shopping',
    text: 'Kitchen restock: wheat flour, sugar, green tea, black pepper, mustard oil, salt',
  },
  {
    label: 'shopping',
    text: 'Gym bag checklist: water bottle, microfiber towel, protein shaker, wrist wraps, extra tee',
  },

  // ======================== GENERAL (14 samples) ========================
  {
    label: 'general',
    text: 'Submit college project report and finalize ESP32 firmware documentation before 6 PM',
  },
  {
    label: 'general',
    text: 'Renew gym membership and pick up laundry before 8:00 PM',
  },
  {
    label: 'general',
    text: 'Wi-Fi Password OfficeGuest5G Pass Key: RoboDesk#2026',
  },
  {
    label: 'general',
    text: 'INTERNAL MEMO To: Engineering Team From: CTO Subject: Production Release Freeze Effective 24 Dec 2026 Please merge all hotfixes before 5:00 PM',
  },
  {
    label: 'general',
    text: 'RESUME Jayesh Mahajan Software Engineer Skills: Flutter, Node.js, MongoDB, ESP32, Python Experience: Built Notee Cue IoT Companion',
  },
  {
    label: 'general',
    text: 'Dear HR Team, Please accept this email as my application for the Backend Developer Internship. Attached is my updated CV and GitHub portfolio.',
  },
  {
    label: 'general',
    text: 'Lecture Notes Operating Systems Unit 3 Deadlock Prevention Mutual Exclusion Hold and Wait Circular Wait Banker Algorithm Exam 28 Dec',
  },
  {
    label: 'general',
    text: 'Car Service Reminder Honda City MH12XY9081 Periodic 40000km service Oil filter change Wheel alignment Tomorrow 10:00 AM',
  },
  {
    label: 'general',
    text: 'Passport Renewal Application File No PN2026881920 PSK Mundhwa Pune Appointment 29 Dec 11:30 AM Carry Aadhaar and PAN',
  },
  {
    label: 'general',
    text: 'Home WiFi Credentials Network SSID: HomeFiber_5G Security: WPA2 Password: SkyBlue#8841',
  },
  {
    label: 'general',
    text: 'Project Proposal: Smart Desk Companion using ESP32-C3 OLED Display and BLE Sync Deadline 15 Jan',
  },
  {
    label: 'general',
    text: 'Follow up with mentor regarding IEEE paper draft and submit camera-ready PDF by Friday 05:00 PM',
  },
  {
    label: 'general',
    text: 'Bank Locker Key Safe Combination: 42-18-09 Branch: SBI Deccan Gymkhana',
  },
  {
    label: 'general',
    text: 'Call Mom at 08:30 PM and confirm weekend dinner plan',
  },

  // ======================== MEDICAL (6 samples) ========================
  {
    label: 'medical',
    text: 'Apollo Clinic Medical Prescription Dr. A. Mehta MD Tab Augmentin 625mg 1 tab twice daily for 5 days Follow-up Appointment 28/12/2026 10:30 AM Token 19',
  },
  {
    label: 'medical',
    text: 'Pathology Lab Report SRL Diagnostics Patient Jayesh Hemoglobin 14.2 g/dL Fasting Blood Sugar 92 mg/dL Report Date 21 Dec 2026',
  },
  {
    label: 'medical',
    text: 'Dental Treatment Plan SmileCare Clinic Root Canal Sitting 2 Scheduled 30 Dec 04:00 PM Dr. Joshi Estimated Cost Rs 4500',
  },
  {
    label: 'medical',
    text: 'Vaccination Certificate CoWIN Beneficiary ID 882910384712 Dose 2 Completed Hospital Ruby Hall Clinic Pune',
  },
  {
    label: 'medical',
    text: 'Eye Prescription Lenskart Optometry Right Eye -1.25 Left Eye -1.50 PD 63mm Valid 1 Year',
  },
  {
    label: 'medical',
    text: 'Discharge Summary Jehangir Hospital Admission 10 Dec Discharge 12 Dec Follow-up OPD Room 14 Next Visit 19 Dec 11:00 AM',
  },
  {
    label: 'medical',
    text: 'Prescription Card Dr. Kulkarni Cardiologist Tab Telma 40mg 1 daily morning BP Checkup after 14 days Clinic MG Road',
  },
  {
    label: 'medical',
    text: 'MRI Scan Report Ruby Hall Diagnostics Brain MRI Normal Study Referring Physician Dr. Deshmukh Report ID RHD4410',
  },
  {
    label: 'medical',
    text: 'Pediatric Vaccination Schedule Baby Aarav MMR Dose Due 15 Jan 2027 10:00 AM Cloudnine Hospital',
  },
  {
    label: 'medical',
    text: 'Physiotherapy Rehab Plan OrthoCare Clinic Knee Strengthening 3 sessions/week Slot 05:00 PM Therapist Neha',
  },

  // ======================== LEGAL / CONTRACTS (10 samples) ========================
  {
    label: 'legal',
    text: 'RESIDENTIAL RENTAL AGREEMENT Landlord Ramesh Patil Tenant Jayesh Flat 402 Monthly Rent Rs 16500 Security Deposit Rs 40000 Effective Date 01 Jan 2027 Lock-in 6 Months',
  },
  {
    label: 'legal',
    text: 'NON-DISCLOSURE AGREEMENT NDA Between GetFly Technologies and Partner Effective 15 Dec 2026 Term 2 Years Governing Law Pune Jurisdiction',
  },
  {
    label: 'legal',
    text: 'EMPLOYMENT OFFER LETTER Role Software Engineer CTC Rs 850000 per annum Joining Date 15 Jan 2027 Location Bengaluru Probation 6 Months',
  },
  {
    label: 'legal',
    text: 'HEALTH INSURANCE POLICY HDFC Ergo Policy No 2918-4401-8821 Sum Insured Rs 500000 Expiry Date 31 Mar 2027 Cashless Network',
  },
  {
    label: 'legal',
    text: 'PRODUCT WARRANTY CARD Dell Inspiron 15 Service Tag 8H9K2L1 Warranty Valid Until 20 Nov 2028 Onsite Support',
  },
  {
    label: 'legal',
    text: 'VEHICLE INSURANCE CERTIFICATE Bajaj Allianz Policy #BA-992014 Vehicle MH12XY9081 IDV Rs 650000 Valid Till 14 Feb 2027',
  },
  {
    label: 'legal',
    text: 'SERVICE LEVEL AGREEMENT SLA Cloud Hosting Uptime 99.9% Notice Period 30 Days Governing Law India Contract #SLA-2026-11',
  },
  {
    label: 'legal',
    text: 'LIFE INSURANCE PREMIUM RECEIPT LIC Policy No 901827364 Sum Assured Rs 1000000 Next Renewal 10 Feb 2027',
  },
  {
    label: 'legal',
    text: 'FREELANCE CONSULTING CONTRACT Client Apex Labs Scope Mobile App Delivery Milestone 20 Jan 2027 IP Assignment Clause',
  },
  {
    label: 'legal',
    text: 'EXTENDED WARRANTY CERTIFICATE AppleCare+ MacBook Pro Serial C02ZN1234 Coverage Ends 12 Aug 2028',
  },

  // ======================== ACADEMIC / EXAMS (10 samples) ========================
  {
    label: 'academic',
    text: 'University Semester Exam Admit Card Roll No CS2026042 Subject Distributed Systems Exam Date 05/01/2027 09:30 AM Venue Main Hall Room 302',
  },
  {
    label: 'academic',
    text: 'GATE 2027 Hall Ticket Registration ID CS27S4910283 Exam Center ION Digital Zone Hadapsar Pune Date 08 Feb 2027 Reporting Time 08:30 AM',
  },
  {
    label: 'academic',
    text: 'College Assignment Submission DBMS Mini Project Deadline 29 Dec 2026 11:59 PM Upload on Moodle Portal',
  },
  {
    label: 'academic',
    text: 'IELTS Test Confirmation Candidate No 19283746 Test Date 18 Jan 2027 Speaking 02:15 PM British Council Pune',
  },
  {
    label: 'academic',
    text: 'Course Completion Certificate NPTEL Cloud Computing Score 88% Elite Gold Roll No NPTEL26CS112',
  },
  {
    label: 'academic',
    text: 'Final Year Viva Schedule Team 04 Project Notee Cue Date 12 Jan 2027 11:00 AM Lab 3B Guide Prof. Kulkarni',
  },
  {
    label: 'academic',
    text: 'Semester Marksheet Pune University SGPA 9.14 Seat No S190441223 Result Pass Distinction',
  },
  {
    label: 'academic',
    text: 'Practical Exam Timetable Computer Networks Batch B2 Date 03 Jan 2027 02:00 PM Lab 401',
  },
  {
    label: 'academic',
    text: 'Scholarship Application Receipt MahaDBT Application ID 2627PUNE881920 Status Approved Institute Verification',
  },
  {
    label: 'academic',
    text: 'Workshop Registration AI & Embedded Systems IIT Bombay Techfest Pass #TF26-9910 Auditorium 10:00 AM',
  },

  // ======================== SHIPPING / LOGISTICS (10 samples) ========================
  {
    label: 'shipping',
    text: 'BlueDart Shipment Tracking AWB 77120938102 Status Out for Delivery Expected Today by 07:00 PM Destination Kothrud Pune',
  },
  {
    label: 'shipping',
    text: 'Amazon Order Dispatched Order #404-9918273-1120491 Item ESP32-C3 SuperMini 2pcs Arriving Tomorrow by 09:00 PM OTP Required on Delivery',
  },
  {
    label: 'shipping',
    text: 'Delhivery Courier Update Tracking ID DL9928173645 In Transit Pune Hub Expected Delivery 26 Dec 2026',
  },
  {
    label: 'shipping',
    text: 'FedEx International Priority Tracking 784910293847 Estimated Delivery Mon 28 Dec before 12:00 PM Signature Required',
  },
  {
    label: 'shipping',
    text: 'Flipkart Delivery Update Order ID OD2291837461 Delivery PIN 4912 Arriving Today 06:00 PM',
  },
  {
    label: 'shipping',
    text: 'India Post Speed Post Tracking EM491029384IN Dispatched from Mumbai GPO 22 Dec 2026',
  },
  {
    label: 'shipping',
    text: 'DHL Express Waybill 5510293847 Customs Cleared Delivery Scheduled 27 Dec 2026 03:00 PM',
  },
  {
    label: 'shipping',
    text: 'DTDC Courier Consignment No D88192034 Out for Delivery Pune Wakad Hub Contact Courier',
  },
  {
    label: 'shipping',
    text: 'Ecom Express Shipment AWB EE771920384 Arriving Today PIN Code 411014 Cash on Delivery Rs 499',
  },
  {
    label: 'shipping',
    text: 'Robu.in Electronics Order Shipped Order #RB991204 OLED Display Module Tracking BlueDart 881920312',
  },

  // ======================== BANKING / FINANCE (10 samples) ========================
  {
    label: 'banking',
    text: 'SBI Savings Account Statement Account XXXX4912 Available Balance Rs 48250.50 Last Transaction UPI Debit Rs 630.00 on 23 Dec 2026',
  },
  {
    label: 'banking',
    text: 'HDFC Bank Fixed Deposit Advice FD No 503001928374 Principal Rs 100000 Interest 7.25% Maturity Date 15 Dec 2027',
  },
  {
    label: 'banking',
    text: 'NEFT Fund Transfer Confirmation UTR HDFCN26357891024 Amount Rs 15000 Credited to Beneficiary Account',
  },
  {
    label: 'banking',
    text: 'Mutual Fund SIP Confirmation Groww Folio 9918273645 Nifty 50 Index Fund Monthly SIP Rs 5000 Next Debit 05 Jan 2027',
  },
  {
    label: 'banking',
    text: 'Income Tax Return ITR-V Acknowledgment Ack No 991827364501928 Assessment Year 2026-27 Refund Rs 4200',
  },
  {
    label: 'banking',
    text: 'Loan EMI Schedule Car Loan Account LN882910 EMI Amount Rs 14850 Auto-Debit Date 07 Jan 2027',
  },
  {
    label: 'banking',
    text: 'IMPS Transaction Receipt Ref No 635719283746 Amount Rs 8500 Transferred to Savings Account XXXX1102',
  },
  {
    label: 'banking',
    text: 'PPF Account Passbook Summary Account 30192837461 Current Balance Rs 245000 Interest Credited 7.1%',
  },
  {
    label: 'banking',
    text: 'Zerodha Demat Holding Statement Client ID ZN4412 Portfolio Value Rs 184500 Unrealized P&L +14.2%',
  },
  {
    label: 'banking',
    text: 'UPI AutoPay Mandate Approved Mandate ID UPI99182736 Max Limit Rs 2000 Monthly',
  },
];

export const LINE_SALIENCE_DATA = [
  // SALIENT LINES across all domains
  { label: 'salient', text: 'Pune-Shirpur on Thursday, 10 December 2026' },
  { label: 'salient', text: 'Ticket Number: TVD592612517 | PNR No: 124688' },
  { label: 'salient', text: 'Journey Date and Time 10/12/2026, 07:50 PM' },
  { label: 'salient', text: 'Passenger Details Seat no Jayesh 21Yrs MALE C' },
  { label: 'salient', text: 'Boarding Point Kharadi Bypass Ranka Jwellary' },
  { label: 'salient', text: 'Rs. 630.0 Ticket Price' },
  { label: 'salient', text: 'Train No 12951 Mumbai Rajdhani' },
  { label: 'salient', text: 'Coach B4 Seat 36 LB' },
  { label: 'salient', text: 'PNR No: 4521890412' },
  { label: 'salient', text: 'Departure 17:00 Platform 4' },
  { label: 'salient', text: 'Flight 6E 2041 DEL to BOM' },
  { label: 'salient', text: 'Boarding Gate 24B Seat 12A' },
  { label: 'salient', text: 'Terminal 3 Departure 08:15 AM' },
  { label: 'salient', text: 'Check-in 14 Dec 2026 02:00 PM' },
  { label: 'salient', text: 'Check-out 16 Dec 2026 11:00 AM' },
  { label: 'salient', text: 'Booking ID OYO772910 Amount Paid Rs 1699' },
  { label: 'salient', text: 'Screen 3 Seat J12 J13 Showtime 07:30 PM' },
  { label: 'salient', text: 'Meeting ID 849 2019 4412 Passcode 928174' },
  { label: 'salient', text: 'Due Date 25 Dec 2026 Amount Payable Rs 1840' },
  { label: 'salient', text: 'Invoice No: INV-2026-0842 Total Amount Rs 29500' },
  { label: 'salient', text: 'PO Number: PO-99210 Total Order Value $2100.00' },
  { label: 'salient', text: 'Bill No 449102 Net Payable Rs 445.00' },
  { label: 'salient', text: 'Grand Total Rs 588.50 Paid via UPI' },
  { label: 'salient', text: 'Consumer No 170029384712 Due Date 25 Dec 2026' },
  { label: 'salient', text: 'Doctor Appointment Dr Sharma 15 Dec 05:30 PM Token 14' },
  { label: 'salient', text: 'Wi-Fi Password OfficeGuest5G Pass Key: RoboDesk#2026' },
  { label: 'salient', text: 'Submit college project report before 6 PM' },
  { label: 'salient', text: 'Deadline 15 Jan Subject: Production Release Freeze' },
  { label: 'salient', text: 'Passport Appointment 29 Dec 11:30 AM PSK Mundhwa' },
  { label: 'salient', text: 'Milk Bread Eggs Butter Coffee Beans' },
  { label: 'salient', text: 'Mumbai Central to New Delhi' },
  { label: 'salient', text: 'Gate A14 Seat 18F' },
  { label: 'salient', text: 'Confirmation Code HM92KX41' },
  { label: 'salient', text: 'Roll No CS2026042 Exam Date 05/01/2027 09:30 AM' },
  { label: 'salient', text: 'AWB 77120938102 Expected Delivery Today 07:00 PM' },
  { label: 'salient', text: 'Tab Augmentin 625mg 1 tab twice daily for 5 days' },
  { label: 'salient', text: 'Monthly Rent Rs 16500 Effective Date 01 Jan 2027' },
  { label: 'salient', text: 'Policy No 2918-4401-8821 Expiry Date 31 Mar 2027' },
  { label: 'salient', text: 'Available Balance Rs 48250.50 Account XXXX4912' },
  { label: 'salient', text: 'Joining Date 15 Jan 2027 CTC Rs 850000' },
  { label: 'salient', text: 'DEL to BOM 08:15 AM' },
  { label: 'salient', text: 'Pune to Mumbai Departure 06:15 AM' },

  // NOISE LINES across all domains
  { label: 'noise', text: 'Cancellation policy' },
  { label: 'noise', text: 'Your current cancellation charges according to the cancellation policy is highlighted below' },
  { label: 'noise', text: 'Cancellation time Cancellation charges' },
  { label: 'noise', text: 'Before 3rd Dec 07:00 PM ₹540(90%)' },
  { label: 'noise', text: 'From 3rd Dec 07:00 PM Until 7th Dec 07:00 PM ₹480(80%)' },
  { label: 'noise', text: 'Cancellation charges are computed on per seat basis.' },
  { label: 'noise', text: 'For Group bookings, cancellation of individual seats is allowed.' },
  { label: 'noise', text: 'Note: Cancellation charges mentioned above are excluding GST.' },
  { label: 'noise', text: 'How to cancel your ticket on redbus app' },
  { label: 'noise', text: 'Go to my bookings and choose the journey and cancel the ticket' },
  { label: 'noise', text: 'Need help? redBuddy is here for you!' },
  { label: 'noise', text: '24x7 support Quick Resolution Multilingual' },
  { label: 'noise', text: 'CHAT WITH REDBUDDY' },
  { label: 'noise', text: 'Terms and conditions' },
  { label: 'noise', text: 'Hurray!! You have saved Rs. 30.00 and earned a cashback of Rs. 30.0 on this booking' },
  { label: 'noise', text: 'Cashback of Rs. 30.0 will be credited to your redBus wallet post journey' },
  { label: 'noise', text: 'Current redBus wallet balance ₹ 306.5' },
  { label: 'noise', text: 'inclusive of GST' },
  { label: 'noise', text: 'Download our mobile app for exciting offers and discounts' },
  { label: 'noise', text: 'Please carry a valid government photo ID proof during travel' },
  { label: 'noise', text: 'This is a computer generated invoice and does not require signature' },
  { label: 'noise', text: 'Customer care toll free helpline 1800' },
  { label: 'noise', text: 'Adobe Identity UCS' },
  { label: 'noise', text: 'wkhtmltopdf 0.12.6 Qt 4.8.7' },
  { label: 'noise', text: 'D:20261223085204Z' },
  { label: 'noise', text: 'Follow us on Instagram Facebook Twitter' },
  { label: 'noise', text: 'All disputes subject to local jurisdiction only' },
  { label: 'noise', text: 'Do not share your OTP or password with anyone' },
  { label: 'noise', text: 'Thank you for shopping with us! Visit again!' },
  { label: 'noise', text: 'Goods once sold will not be taken back or exchanged' },
  { label: 'noise', text: 'E. & O.E. Subject to Pune Jurisdiction' },
  { label: 'noise', text: 'Save trees! Think before you print this email.' },
  { label: 'noise', text: 'This email and any attachments are confidential and intended solely for the recipient.' },
  { label: 'noise', text: 'Unsubscribe from promotional emails' },
];
