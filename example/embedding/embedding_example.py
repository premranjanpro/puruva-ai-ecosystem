"""
====================================================================
EMBEDDING EXAMPLE (OpenAI)
====================================================================
Embedding kya hota hai?
- Embedding kisi bhi text (word, sentence, paragraph) ko numbers ki ek
  list (vector) mein convert karta hai.
- Jo sentences meaning mein similar hote hain, unke numbers (vectors)
  bhi ek dusre ke close hote hain.
====================================================================
"""

import os
from pathlib import Path
from openai import OpenAI  # OpenAI API se connect karne ke liye official library


def load_api_key() -> str:
    """
    Parent folder ('example/api_key.txt') se OpenAI API key read karta hai.
    """
    # Current file ke parent folder (example/) mein api_key.txt ka path banate hain
    key_file = Path(__file__).resolve().parent.parent / "api_key.txt"

    if not key_file.exists():
        raise FileNotFoundError(f"API key file nahi mili: {key_file}")

    # File ki lines padhkar key nikalte hain (comments '#' aur blank lines skip karte hain)
    for line in key_file.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("OPENAI_API_KEY="):
            api_key = line.split("=", 1)[1].strip().strip('"').strip("'")
        else:
            api_key = line

        if api_key and api_key != "YOUR_OPENAI_API_KEY_HERE":
            return api_key

    raise ValueError(
        "Please 'example/api_key.txt' file mein apna valid OpenAI API key add karein!"
    )


def main():
    # Step 1: API key load karna aur OpenAI client initialize karna
    api_key = load_api_key()
    client = OpenAI(api_key=api_key)

    # Step 2: Kuch chote sample texts jinke hum embeddings banayenge
    texts = [
        "Apple is a sweet fruit.",
        "Mango is my favorite fruit.",
        "Cars run fast on the highway.",
    ]

    print("OpenAI se embeddings generate ho rahe hain...\n")

    # Step 3: OpenAI Embedding API call karna
    # 'text-embedding-3-small' OpenAI ka fast aur sasta embedding model hai
    response = client.embeddings.create(
        model="text-embedding-3-small",
        input=texts,
    )

    # Step 4: Response se har text ka embedding vector nikalna aur print karna
    for index, item in enumerate(response.data):
        vector = item.embedding  # Yeh float numbers ki ek list hoti hai (1536 numbers)
        print(f"Text {index + 1}: {texts[index]}")
        print(f"  -> Vector length (dimensions): {len(vector)}")
        print(f"  -> First 5 numbers: {vector[:5]}\n")

    print("Done! Aapne dekha ki har sentence numbers ke vector mein convert ho gaya.")


if __name__ == "__main__":
    # Script run hone par main() function call hota hai
    main()
