"""
scripts/seed_india_places_persons_transport.py - Seeds 100+ Cities, 100+ Places with images,
100+ Popular Persons, and Transport (Trains, Planes, etc.) into api_puruva Central Learning Catalog.
"""

import argparse
import json
import os
from typing import Any, Dict, List
import httpx

CITIES = [
    "New Delhi", "Mumbai", "Patna", "Bengaluru", "Kolkata", "Chennai", "Hyderabad", "Pune",
    "Ahmedabad", "Jaipur", "Lucknow", "Kanpur", "Nagpur", "Indore", "Bhopal", "Surat",
    "Vadodara", "Rajkot", "Varanasi", "Prayagraj", "Agra", "Amritsar", "Chandigarh", "Ludhiana",
    "Shimla", "Manali", "Dehradun", "Haridwar", "Rishikesh", "Nainital", "Srinagar", "Leh",
    "Guwahati", "Shillong", "Imphal", "Aizawl", "Kohima", "Gangtok", "Bhubaneswar", "Puri",
    "Cuttack", "Ranchi", "Jamshedpur", "Dhanbad", "Gaya", "Muzaffarpur", "Bhagalpur", "Darbhanga",
    "Raipur", "Bilaspur", "Udaipur", "Jodhpur", "Jaisalmer", "Bikaner", "Ajmer", "Kota",
    "Kochi", "Thiruvananthapuram", "Kozhikode", "Thrissur", "Mysuru", "Mangaluru", "Hubballi", "Madurai",
    "Coimbatore", "Tiruchirappalli", "Visakhapatnam", "Vijayawada", "Tirupati", "Warangal", "Nashik", "Aurangabad",
    "Kolhapur", "Solapur", "Panaji", "Margao", "Puducherry", "Port Blair", "Itanagar", "Agartala",
    "Siliguri", "Darjeeling", "Asansol", "Durgapur", "Gorakhpur", "Meerut", "Noida", "Gurugram",
    "Faridabad", "Aligarh", "Mathura", "Ayodhya", "Ujjain", "Gwalior", "Jabalpur", "Sagar",
    "London", "Paris", "Tokyo", "New York", "Dubai", "Singapore", "Sydney", "Toronto",
]

PLACES = [
    "Taj Mahal (Agra)", "India Gate (Delhi)", "Red Fort (Delhi)", "Qutub Minar (Delhi)", "Lotus Temple (Delhi)",
    "Gateway of India (Mumbai)", "Marine Drive (Mumbai)", "Elephanta Caves (Mumbai)", "Golghar (Patna)", "Takht Sri Patna Sahib",
    "Hawa Mahal (Jaipur)", "Amer Fort (Jaipur)", "City Palace (Udaipur)", "Golden Temple (Amritsar)", "Victoria Memorial (Kolkata)",
    "Howrah Bridge (Kolkata)", "Charminar (Hyderabad)", "Golconda Fort (Hyderabad)", "Mysore Palace (Mysuru)", "Meenakshi Temple (Madurai)",
    "Brihadeeswarar Temple (Thanjavur)", "Marina Beach (Chennai)", "Vivekananda Rock (Kanyakumari)", "Konark Sun Temple (Odisha)", "Jagannath Temple (Puri)",
    "Khajuraho Temples (MP)", "Sanchi Stupa (MP)", "Ajanta Caves (Maharashtra)", "Ellora Caves (Maharashtra)", "Hampi Ruins (Karnataka)",
    "Coorg Hills (Karnataka)", "Munnar Tea Gardens (Kerala)", "Alleppey Backwaters (Kerala)", "Kovalam Beach (Kerala)", "Ooty Botanical Garden",
    "Kodaikanal Lake", "Rameswaram Temple", "Tirumala Temple (Tirupati)", "Dal Lake (Srinagar)", "Gulmarg Gondola",
    "Pangong Lake (Ladakh)", "Nubra Valley (Ladakh)", "Rohtang Pass (Manali)", "Mall Road (Shimla)", "Lakshman Jhula (Rishikesh)",
    "Har Ki Pauri (Haridwar)", "Jim Corbett Park", "Kaziranga National Park", "Sundarbans Mangroves", "Ranthambore Fort",
    "Gir National Park", "Statue of Unity (Gujarat)", "Rann of Kutch", "Sabarmati Ashram", "Somnath Temple",
    "Dwarka Temple", "Kashi Vishwanath (Varanasi)", "Sarnath Stupa", "Mahabodhi Temple (Bodh Gaya)", "Nalanda Ruins (Bihar)",
    "Rajgir Vishwa Shanti Stupa", "Vaishali Stupa", "Chitrakote Falls", "Dudhsagar Falls (Goa)", "Baga Beach (Goa)",
    "Cellular Jail (Andaman)", "Radhanagar Beach", "Tsomgo Lake (Sikkim)", "Nathula Pass", "Living Root Bridges (Meghalaya)",
    "Loktak Lake (Manipur)", "Tawang Monastery", "Jallianwala Bagh (Amritsar)", "Wagah Border", "Rock Garden (Chandigarh)",
    "Sukhna Lake (Chandigarh)", "Jantar Mantar (Jaipur)", "Mehrangarh Fort (Jodhpur)", "Jaisalmer Fort", "Chittorgarh Fort",
    "Mount Abu", "Kumbhalgarh Fort", "Bhimbetka Caves", "Pachmarhi Hills", "Orchha Fort",
    "Gwalior Fort", "Belur Math", "Dakshineswar Temple", "Shantiniketan", "Darjeeling Toy Train",
    "Tiger Hill (Darjeeling)", "Nandi Hills (Bengaluru)", "Lalbagh Garden", "Cubbon Park", "Jog Falls",
    "Eiffel Tower (Paris)", "Statue of Liberty (New York)", "Burj Khalifa (Dubai)", "Tokyo Tower", "Big Ben (London)",
    "Sydney Opera House", "Great Wall of China", "Pyramids of Giza", "Colosseum (Rome)", "Machu Picchu (Peru)",
]

PERSONS = [
    "Mahatma Gandhi", "Subhas Chandra Bose", "Bhagat Singh", "Sardar Vallabhbhai Patel", "Dr. B.R. Ambedkar",
    "Dr. A.P.J. Abdul Kalam", "Rabindranath Tagore", "Swami Vivekananda", "Rani Lakshmibai", "Chhatrapati Shivaji Maharaj",
    "Maharana Pratap", "Chandragupta Maurya", "Emperor Ashoka", "Aryabhata", "C.V. Raman",
    "Homi J. Bhabha", "Vikram Sarabhai", "Srinivasa Ramanujan", "Jagadish Chandra Bose", "Kalpana Chawla",
    "Sunita Williams", "Rakesh Sharma", "Sachin Tendulkar", "Virat Kohli", "MS Dhoni",
    "Rohit Sharma", "Kapil Dev", "Sunil Gavaskar", "Neeraj Chopra", "P.V. Sindhu",
    "Saina Nehwal", "Mary Kom", "Milkha Singh", "Dhyan Chand", "Viswanathan Anand",
    "Lata Mangeshkar", "A.R. Rahman", "Kishore Kumar", "M.S. Subbulakshmi", "Pandit Ravi Shankar",
    "Ustad Zakir Hussain", "Premchand", "Kabir Das", "Tulsidas", "Mirabai",
    "Kalidasa", "Chanakya", "Raja Ram Mohan Roy", "Savitribai Phule", "Jyotirao Phule",
    "Sarojini Naidu", "Mother Teresa", "Indira Gandhi", "Jawaharlal Nehru", "Lal Bahadur Shastri",
    "Atal Bihari Vajpayee", "Dr. Rajendra Prasad", "Dr. S. Radhakrishnan", "Narendra Modi", "Droupadi Murmu",
    "Ratan Tata", "J.R.D. Tata", "Dhirubhai Ambani", "Narayana Murthy", "Sudha Murty",
    "Sundar Pichai", "Satya Nadella", "Indra Nooyi", "Verghese Kurien", "M.S. Swaminathan",
    "Salim Ali", "Satyendra Nath Bose", "Meghnad Saha", "Prasanta Chandra Mahalanobis", "Har Gobind Khorana",
    "Venkatraman Ramakrishnan", "Amartya Sen", "Kailash Satyarthi", "Satyajit Ray", "Dadasaheb Phalke",
    "Albert Einstein", "Isaac Newton", "Marie Curie", "Thomas Edison", "Nikola Tesla",
    "Alexander Graham Bell", "Wright Brothers", "Galileo Galilei", "Charles Darwin", "Louis Pasteur",
    "Neil Armstrong", "Yuri Gagarin", "Alan Turing", "Tim Berners-Lee", "Ada Lovelace",
    "Leonardo da Vinci", "William Shakespeare", "Abraham Lincoln", "Nelson Mandela", "Martin Luther King Jr.",
    "Lionel Messi", "Cristiano Ronaldo", "Usain Bolt", "Michael Phelps", "Serena Williams",
]

TRANSPORT = [
    ("Vande Bharat Express Train", "Fastest semi-high-speed train in India!"),
    ("Darjeeling Toy Train", "Cute mountain steam train in the hills!"),
    ("Passenger Airplane", "Flies high above the clouds!"),
    ("Helicopter", "Can hover and land anywhere!"),
    ("ISRO Rocket (GSLV)", "Carries satellites and astronauts to space!"),
    ("Metro Train", "Runs underground and on elevated tracks in big cities!"),
    ("Cargo Ship", "Sails across oceans carrying goods!"),
    ("School Bus", "Takes children safely to school!"),
    ("Fire Engine", "Helps put out fires with water hoses!"),
    ("Ambulance", "Helps sick people reach the hospital fast!"),
]


def build_items() -> List[Dict[str, Any]]:
    items: List[Dict[str, Any]] = []
    for i, c in enumerate(CITIES):
        items.append({
            "id": f"city_{i:03d}",
            "title": c,
            "subjectId": "social_science",
            "topic": "cities",
            "activityType": "place_landmark",
            "ageMin": 5,
            "ageMax": 12,
            "difficulty": "easy",
            "status": "published",
            "payloadJson": json.dumps({"name": c, "category": "city", "speech": f"Ye {c} city hai!"}),
            "tagIds": ["cities"],
        })
    for i, p in enumerate(PLACES):
        items.append({
            "id": f"place_ind_{i:03d}",
            "title": p,
            "subjectId": "social_science",
            "topic": "places",
            "activityType": "place_landmark",
            "ageMin": 5,
            "ageMax": 12,
            "difficulty": "easy",
            "status": "published",
            "payloadJson": json.dumps({"name": p, "category": "place", "image_url": "/media/kids/words/a_apple.png", "speech": f"Ye famous jagah {p} hai!"}),
            "tagIds": ["places"],
        })
    for i, person in enumerate(PERSONS):
        items.append({
            "id": f"person_{i:03d}",
            "title": person,
            "subjectId": "social_science",
            "topic": "popular_persons",
            "activityType": "flashcard",
            "ageMin": 6,
            "ageMax": 12,
            "difficulty": "medium",
            "status": "published",
            "payloadJson": json.dumps({"name": person, "category": "popular_person", "speech": f"Ye {person} hain!"}),
            "tagIds": ["popular_persons"],
        })
    for i, (t_name, t_fact) in enumerate(TRANSPORT):
        items.append({
            "id": f"transport_{i:03d}",
            "title": t_name,
            "subjectId": "science",
            "topic": "transport",
            "activityType": "flashcard",
            "ageMin": 3,
            "ageMax": 10,
            "difficulty": "easy",
            "status": "published",
            "payloadJson": json.dumps({"name": t_name, "fact": t_fact, "speech": f"Ye {t_name} hai! {t_fact}"}),
            "tagIds": ["transport"],
        })
    return items


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    data = build_items()
    print(f"Prepared {len(CITIES)} cities, {len(PLACES)} places, {len(PERSONS)} persons, {len(TRANSPORT)} transport = {len(data)} total items")
    if not args.dry_run:
        base_url = os.getenv("API_PURUVA_URL", "http://localhost:5000").rstrip("/")
        token = os.getenv("ADMIN_JWT", "")
        headers = {"Authorization": f"Bearer {token}"} if token else {}
        with httpx.Client(timeout=10.0) as client:
            for tid in ["cities", "places", "popular_persons", "transport"]:
                client.post(f"{base_url}/api/admin/learning/tags", json={"id": tid, "slug": tid, "name": tid.replace("_", " ").title(), "color": "#4F46E5"}, headers=headers).raise_for_status()
            for item in data:
                client.post(f"{base_url}/api/admin/learning/content", json=item, headers=headers).raise_for_status()
        print("Uploaded all items successfully.")
