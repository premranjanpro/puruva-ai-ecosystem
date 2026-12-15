"""
====================================================================
BOOKING AGENT EXAMPLE (Pickup, Drop, Vehicle Type) - Standalone (No DB)
====================================================================
Yeh example kya dikhata hai?
- Ek AI Agent user se baat karke 3 zaroori cheezein (slots) collect karta hai:
  1. pickup (Kahan se jana hai)
  2. drop (Kahan jana hai)
  3. vehicle_type (Bike, Auto, Sedan, ya SUV)
- Koi Database use nahi ho raha! Sab data ek Python dictionary
  'booking_state' (memory) mein store hota hai.
- Jab tak teeno fields nahi mil jate, AI politely missing field poochta hai.
- Teeno milne par user se confirm karke booking complete karta hai.
====================================================================
"""

import json
from pathlib import Path
from openai import OpenAI


def load_api_key() -> str:
    """example/api_key.txt se OpenAI API key load karta hai."""
    key_file = Path(__file__).resolve().parent.parent / "api_key.txt"
    if not key_file.exists():
        raise FileNotFoundError(f"API key file nahi mili: {key_file}")

    for line in key_file.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        api_key = line.split("=", 1)[1].strip().strip('"').strip("'") if line.startswith("OPENAI_API_KEY=") else line
        if api_key and api_key != "YOUR_OPENAI_API_KEY_HERE":
            return api_key

    raise ValueError("Please 'example/api_key.txt' mein apna valid OpenAI API key add karein!")


# --------------------------------------------------------------------
# In-Memory Booking State (No Database - sirf ek Python dictionary)
# --------------------------------------------------------------------
booking_state = {
    "pickup": None,
    "drop": None,
    "vehicle_type": None,
    "confirmed": False,
}


def save_booking_details(pickup: str = None, drop: str = None, vehicle_type: str = None) -> str:
    """User ne jo bhi pickup, drop, ya vehicle_type bataya ho use memory mein save karta hai."""
    if pickup:
        booking_state["pickup"] = pickup
    if drop:
        booking_state["drop"] = drop
    if vehicle_type:
        booking_state["vehicle_type"] = vehicle_type

    # Check karte hain kaun-kaun si fields abhi bhi missing hain
    missing = [k for k in ("pickup", "drop", "vehicle_type") if not booking_state[k]]
    return json.dumps({
        "saved_state": booking_state,
        "missing_fields": missing,
    })


def confirm_booking() -> str:
    """Jab teeno details (pickup, drop, vehicle_type) mil jayein tab booking confirm karta hai."""
    missing = [k for k in ("pickup", "drop", "vehicle_type") if not booking_state[k]]
    if missing:
        return json.dumps({
            "success": False,
            "error": f"Booking confirm nahi ho sakti, abhi yeh missing hai: {missing}",
        })

    booking_state["confirmed"] = True
    return json.dumps({
        "success": True,
        "booking_id": "CAB-1001",  # Demo standalone ID
        "details": booking_state,
    })


# OpenAI Tool definitions
TOOLS = [
    {
        "type": "function",
        "function": {
            "name": "save_booking_details",
            "description": "Save pickup location, drop location, and/or vehicle type provided by the user.",
            "parameters": {
                "type": "object",
                "properties": {
                    "pickup": {"type": "string", "description": "Pickup location"},
                    "drop": {"type": "string", "description": "Drop/destination location"},
                    "vehicle_type": {
                        "type": "string",
                        "enum": ["Bike", "Auto", "Sedan", "SUV"],
                        "description": "Type of vehicle",
                    },
                },
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "confirm_booking",
            "description": "Confirm the cab booking once pickup, drop, and vehicle_type are all collected and user agrees.",
            "parameters": {"type": "object", "properties": {}},
        },
    },
]

SYSTEM_PROMPT = """
You are a friendly cab booking assistant (reply in simple Hinglish or English matching the user).
Your job is to collect 3 required details from the user:
1. pickup location
2. drop location
3. vehicle_type (Bike, Auto, Sedan, or SUV)

Rules:
- Whenever the user gives any of these details, IMMEDIATELY call `save_booking_details`.
- If any detail is missing, politely ask the user for the missing detail(s).
- Once all 3 details are saved, summarize them and ask for confirmation, or if the user already said confirm/book, call `confirm_booking`.
"""


def main():
    client = OpenAI(api_key=load_api_key())
    messages = [{"role": "system", "content": SYSTEM_PROMPT}]

    print("============================================")
    print("  Cab Booking AI Agent (Standalone - No DB)")
    print("============================================")
    print("Example: 'Mujhe Andheri se Airport jana hai' ya 'Book a Sedan from Delhi to Noida'")
    print("Band karne ke liye 'exit' likhein.\n")

    while True:
        user_input = input("You: ").strip()
        if not user_input:
            continue
        if user_input.lower() in {"exit", "quit"}:
            print("Bye!")
            break

        messages.append({"role": "user", "content": user_input})

        # LLM ko call karte hain (loop isliye kyunki LLM ek se zyada tool calls kar sakta hai)
        while True:
            response = client.chat.completions.create(
                model="gpt-4o-mini",
                messages=messages,
                tools=TOOLS,
            )
            assistant_msg = response.choices[0].message
            messages.append(assistant_msg)

            if not assistant_msg.tool_calls:
                # Koi tool call nahi hai -> AI ka text reply user ko dikhate hain
                print(f"\nAI: {assistant_msg.content}")
                print(f"[Current Memory State]: {booking_state}\n")
                break

            # Tool calls execute karna
            for tc in assistant_msg.tool_calls:
                func_name = tc.function.name
                func_args = json.loads(tc.function.arguments or "{}")

                if func_name == "save_booking_details":
                    tool_output = save_booking_details(**func_args)
                elif func_name == "confirm_booking":
                    tool_output = confirm_booking()
                else:
                    tool_output = json.dumps({"error": "Unknown tool"})

                print(f"  [Tool Executed: {func_name}({func_args}) -> {tool_output}]")
                messages.append({
                    "role": "tool",
                    "tool_call_id": tc.id,
                    "content": tool_output,
                })

        if booking_state["confirmed"]:
            print("\nBooking Confirmed! Summary:")
            print(json.dumps(booking_state, indent=2))
            break


if __name__ == "__main__":
    main()
