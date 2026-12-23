/**
 * Curated training dataset for Notee Cue's local ML extractor.
 * Covers real-world internet ticket, booking, bill, meeting, and task formats.
 */

export const DOC_CATEGORIES = [
  'bus',
  'train',
  'flight',
  'hotel',
  'event',
  'meeting',
  'bill',
  'shopping',
  'general',
];

export const DOC_TRAINING_DATA = [
  // BUS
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

  // TRAIN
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

  // FLIGHT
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

  // HOTEL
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

  // EVENT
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

  // MEETING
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

  // BILL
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
    text: 'AWS Monthly Invoice Account 8821903412 Amount Due $42.50 Due Date 31 Dec',
  },

  // SHOPPING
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

  // GENERAL
  {
    label: 'general',
    text: 'Submit college project report and finalize ESP32 firmware documentation before 6 PM',
  },
  {
    label: 'general',
    text: 'Pack passport, power bank, USB-C cable, sunglasses, and rain jacket for weekend trip',
  },
  {
    label: 'general',
    text: 'Renew gym membership and pick up laundry before 8:00 PM',
  },
  {
    label: 'general',
    text: 'Wi-Fi Password OfficeGuest5G Pass Key: RoboDesk#2026',
  },
];

export const LINE_SALIENCE_DATA = [
  // SALIENT LINES (routes, times, dates, seats, PNR, prices, boarding/dropping, titles)
  { label: 'salient', text: 'Pune-Shirpur on Thursday, 10 December 2026' },
  { label: 'salient', text: 'Ticket Number: TVD592612517 | PNR No: 124688' },
  { label: 'salient', text: 'Journey Date and Time 10/12/2026, 07:50 PM' },
  { label: 'salient', text: 'DROPPING DATE & TIME: 11/12/2026, 06:00 AM' },
  { label: 'salient', text: 'Passenger Details Seat no Jayesh 21Yrs MALE C' },
  { label: 'salient', text: 'Boarding Point Kharadi Bypass Ranka Jwellary' },
  { label: 'salient', text: 'Dropping Point Baneshwari Travels Karvand naka' },
  { label: 'salient', text: 'Rs. 630.0 Ticket Price' },
  { label: 'salient', text: 'Baneshwari Tours And Travels A/C Sleeper (2+1)' },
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
  { label: 'salient', text: 'Mumbai Central to New Delhi' },
  { label: 'salient', text: 'Bangalore to Hyderabad 10:30 PM Seat L4' },
  { label: 'salient', text: 'Fare Rs 1250' },
  { label: 'salient', text: 'Gate A14 Seat 18F' },
  { label: 'salient', text: 'Confirmation Code HM92KX41' },

  // NOISE LINES (policies, cashback, promos, terms, customer care, PDF metadata)
  { label: 'noise', text: 'Cancellation policy' },
  { label: 'noise', text: 'Your current cancellation charges according to the cancellation policy is highlighted below' },
  { label: 'noise', text: 'Cancellation time Cancellation charges' },
  { label: 'noise', text: 'Before 3rd Dec 07:00 PM ₹540(90%)' },
  { label: 'noise', text: 'From 3rd Dec 07:00 PM Until 7th Dec 07:00 PM ₹480(80%)' },
  { label: 'noise', text: 'From 7th Dec 07:00 PM Until 9th Dec 07:00 PM ₹420(70%)' },
  { label: 'noise', text: 'From 9th Dec 07:00 PM Until 10th Dec 07:00 PM ₹600(100%)' },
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
];
