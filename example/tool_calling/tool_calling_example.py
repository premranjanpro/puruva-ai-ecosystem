"""
====================================================================
TOOL CALLING (FUNCTION CALLING) EXAMPLE - Standalone (No DB)
====================================================================
Tool Calling kya hota hai aur kaise kaam karta hai?
- LLM khud real-time calculation, API call, ya local function run nahi kar sakta.
- Hum LLM ko batate hain ki hamare paas kaun-kaun se Python functions ("tools") hain.
- Step 1: User sawal poochta hai.
- Step 2: LLM decide karta hai ki kaunsa tool call karna hai aur arguments (JSON) deta hai.
- Step 3: Hamara Python code us tool function ko run karke result nikalta hai.
- Step 4: Hum tool ka result wapas LLM ko dete hain, aur LLM final jawab banata hai.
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
# 1. Local Python Functions (Ye hamare actual Tools hain - No DB!)
# --------------------------------------------------------------------
def calculate_cab_fare(distance_km: float, vehicle_type: str) -> str:
    """Distance aur vehicle type ke hisaab se estimated kiraya (fare) nikalta hai."""
    # Standalone rates dictionary (no database)
    rates = {
        "bike": 8,
        "auto": 12,
        "sedan": 18,
        "suv": 25,
    }
    rate = rates.get(vehicle_type.lower())
    if rate is None:
        return json.dumps({"error": f"Unknown vehicle_type: {vehicle_type}. Use bike, auto, sedan, or suv."})

    total_fare = distance_km * rate
    return json.dumps({
        "vehicle_type": vehicle_type,
        "distance_km": distance_km,
        "rate_per_km": rate,
        "estimated_fare_inr": total_fare,
    })


# --------------------------------------------------------------------
# 2. Tool Schema (LLM ko batane ke liye ki tool ka naam aur inputs kya hain)
# --------------------------------------------------------------------
TOOLS = [
    {
        "type": "function",
        "function": {
            "name": "calculate_cab_fare",
            "description": "Calculate estimated cab fare in INR based on distance in km and vehicle type.",
            "parameters": {
                "type": "object",
                "properties": {
                    "distance_km": {
                        "type": "number",
                        "description": "Distance in kilometers, e.g., 15",
                    },
                    "vehicle_type": {
                        "type": "string",
                        "enum": ["bike", "auto", "sedan", "suv"],
                        "description": "Type of vehicle",
                    },
                },
                "required": ["distance_km", "vehicle_type"],
            },
        },
    }
]


def main():
    client = OpenAI(api_key=load_api_key())

    # User ka sawal
    user_query = "Mujhe 12 km ke liye Sedan cab book karni hai, kitna kiraya lagega?"
    print(f"Step 1 - User Query: {user_query}\n")

    messages = [
        {"role": "system", "content": "You are a helpful cab assistant. Use tools to calculate fares."},
        {"role": "user", "content": user_query},
    ]

    # Step 2: Pehli API call - LLM ko tools ke saath bhejte hain
    response = client.chat.completions.create(
        model="gpt-4o-mini",
        messages=messages,
        tools=TOOLS,
        tool_choice="auto",
    )

    assistant_msg = response.choices[0].message
    messages.append(assistant_msg)  # Assistant ka tool_call message history mein add karna zaroori hai

    # Step 3: Check karte hain ki LLM ne koi tool call karne ko kaha hai ya nahi
    if assistant_msg.tool_calls:
        for tool_call in assistant_msg.tool_calls:
            func_name = tool_call.function.name
            func_args = json.loads(tool_call.function.arguments)

            print(f"Step 2 - LLM ne Tool Call manga: {func_name}({func_args})")

            # Local Python function run karte hain
            if func_name == "calculate_cab_fare":
                result = calculate_cab_fare(**func_args)
            else:
                result = json.dumps({"error": "Unknown tool"})

            print(f"Step 3 - Python Tool Output: {result}\n")

            # Tool ka result wapas messages mein add karte hain (role="tool")
            messages.append({
                "role": "tool",
                "tool_call_id": tool_call.id,
                "content": result,
            })

        # Step 4: Tool output ke baad LLM ko dubara call karte hain final answer ke liye
        final_response = client.chat.completions.create(
            model="gpt-4o-mini",
            messages=messages,
        )
        print(f"Step 4 - Final Answer from LLM:\n{final_response.choices[0].message.content}")
    else:
        # Agar tool ki zaroorat nahi thi toh seedha jawab print hoga
        print(f"Direct Answer:\n{assistant_msg.content}")


if __name__ == "__main__":
    main()
