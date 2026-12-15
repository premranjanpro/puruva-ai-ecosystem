"""
====================================================================
VECTOR SEARCH EXAMPLE (Mini Vector Database with OpenAI + NumPy)
====================================================================
Vector aur Vector Search kya hota hai?
- Jab hum text ko embedding (numbers ki list) mein badalte hain, use
  'Vector' kehte hain.
- Un vectors ko store karke user ke sawal (query) se sabse milta-julta
  text dhoondhna 'Vector Search' (Semantic Search) kehlata hai.
- Yeh keyword match nahi karta, balki MEANING (matlab) match karta hai!
====================================================================
"""

from pathlib import Path
import numpy as np         # Vector math (cosine similarity) calculate karne ke liye
from openai import OpenAI  # Text ko vector (embedding) mein badalne ke liye


def load_api_key() -> str:
    """
    Parent folder ('example/api_key.txt') se OpenAI API key read karta hai.
    """
    key_file = Path(__file__).resolve().parent.parent / "api_key.txt"

    if not key_file.exists():
        raise FileNotFoundError(f"API key file nahi mili: {key_file}")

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


def get_embedding(client: OpenAI, text: str) -> np.ndarray:
    """
    Kisi bhi ek text ko OpenAI se vector (NumPy array) mein convert karta hai.
    """
    response = client.embeddings.create(
        model="text-embedding-3-small",
        input=text,
    )
    # List ko NumPy array mein badalte hain taaki math calculation easy ho
    return np.array(response.data[0].embedding)


def cosine_similarity(vec_a: np.ndarray, vec_b: np.ndarray) -> float:
    """
    Do vectors ke beech similarity (0 se 1 ke beech) nikalta hai.
    - 1.0 ke jitna paas = utna zyada similar meaning.
    - 0.0 ke jitna paas = utna alag meaning.
    """
    dot_product = np.dot(vec_a, vec_b)
    norm_a = np.linalg.norm(vec_a)
    norm_b = np.linalg.norm(vec_b)
    return float(dot_product / (norm_a * norm_b))


def main():
    # Step 1: API key load karna aur OpenAI client banana
    api_key = load_api_key()
    client = OpenAI(api_key=api_key)

    # Step 2: Hamare sample documents (maan lijiye yeh hamara chota Vector DB hai)
    documents = [
        "Python is a popular programming language for AI.",
        "I love eating fresh mangoes and bananas in summer.",
        "Football is played by two teams of eleven players.",
        "Dogs are loyal pets and love going for walks.",
    ]

    print("Documents ke vectors (embeddings) bana rahe hain...\n")

    # Step 3: Har document ko vector mein convert karke store karna
    vector_store = []
    for doc in documents:
        vec = get_embedding(client, doc)
        vector_store.append((doc, vec))

    # Step 4: User ki search query (Notice: isme exact words match nahi honge, meaning match hoga)
    query = "Which coding language is good for machine learning?"
    print(f"Search Query: '{query}'\n")

    # Query ko bhi vector mein convert karte hain
    query_vector = get_embedding(client, query)

    # Step 5: Query vector ko har stored document vector se compare karna
    results = []
    for doc, doc_vector in vector_store:
        score = cosine_similarity(query_vector, doc_vector)
        results.append((score, doc))

    # Highest similarity score wale result ko sabse upar sort karna
    results.sort(key=lambda x: x[0], reverse=True)

    # Step 6: Results print karna
    print("Search Results (Sabse milta-julta upar):")
    print("-" * 55)
    for score, doc in results:
        print(f"Score: {score:.4f} | Document: {doc}")


if __name__ == "__main__":
    # Script run hone par main() function call hota hai
    main()
