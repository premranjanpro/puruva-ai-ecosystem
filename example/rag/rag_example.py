"""
====================================================================
RAG EXAMPLE (Retrieval-Augmented Generation) - Standalone (No DB)
====================================================================
RAG kya hota hai aur kaise kaam karta hai?
1. Knowledge File (knowledge.txt): Hamara custom data is file mein hai.
2. Chunking & Embedding: File ko chote-chote tukdo (chunks) mein tod kar
   har chunk ka vector (embedding) banaya jata hai (memory mein).
3. Retrieval (Search): Jab user koi sawal poochta hai, toh sawal ka
   vector bana kar sabse milte-julte chunks dhoondhe jate hain.
4. Generation (Answer): Woh chunks + user ka sawal OpenAI LLM ko
   bheje jate hain, taaki LLM sirf hamari file ke base par sahi jawab de!
====================================================================
"""

from pathlib import Path
import numpy as np         # Cosine similarity calculation ke liye
from openai import OpenAI  # Embeddings aur ChatGPT (LLM) response ke liye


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


def get_embedding(client: OpenAI, text: str) -> np.ndarray:
    """Text ko OpenAI embedding vector (NumPy array) mein convert karta hai."""
    response = client.embeddings.create(model="text-embedding-3-small", input=text)
    return np.array(response.data[0].embedding)


def cosine_similarity(vec_a: np.ndarray, vec_b: np.ndarray) -> float:
    """Do vectors ke beech similarity (0 se 1) nikalta hai."""
    return float(np.dot(vec_a, vec_b) / (np.linalg.norm(vec_a) * np.linalg.norm(vec_b)))


def load_knowledge_chunks(file_path: Path) -> list[str]:
    """
    knowledge.txt ko read karke har line/point ko ek chunk banata hai.
    (No database used - sab memory mein list ke andar store hota hai)
    """
    lines = file_path.read_text(encoding="utf-8").splitlines()
    # Blank lines aur title skip karke useful lines rakhte hain
    chunks = [line.strip() for line in lines if line.strip()]
    return chunks


def retrieve_top_chunks(client: OpenAI, query: str, vector_store: list[tuple[str, np.ndarray]], top_k: int = 3) -> list[str]:
    """User ke sawal se sabse zyada match karne wale top_k chunks dhoondhta hai."""
    query_vec = get_embedding(client, query)
    scored = []
    for chunk_text, chunk_vec in vector_store:
        score = cosine_similarity(query_vec, chunk_vec)
        scored.append((score, chunk_text))

    scored.sort(key=lambda x: x[0], reverse=True)
    return [text for _, text in scored[:top_k]]


def ask_rag(client: OpenAI, question: str, context_chunks: list[str]) -> str:
    """
    Retrieved chunks ko context bana kar OpenAI Chat model se jawab leta hai.
    """
    context = "\n".join(context_chunks)
    response = client.chat.completions.create(
        model="gpt-4o-mini",
        messages=[
            {
                "role": "system",
                "content": (
                    "You are a helpful assistant. Answer the user's question ONLY using "
                    "the provided context below. If the answer is not in the context, say "
                    "'Mujhe iski jankari file mein nahi mili.'\n\n"
                    f"Context:\n{context}"
                ),
            },
            {"role": "user", "content": question},
        ],
    )
    return response.choices[0].message.content


def main():
    # Step 1: OpenAI client setup
    client = OpenAI(api_key=load_api_key())

    # Step 2: knowledge.txt load karna aur uske embeddings memory mein banana
    knowledge_file = Path(__file__).resolve().parent / "knowledge.txt"
    chunks = load_knowledge_chunks(knowledge_file)

    print("knowledge.txt load ho rahi hai aur embeddings ban rahe hain...")
    vector_store = [(chunk, get_embedding(client, chunk)) for chunk in chunks]
    print(f"Ready! {len(vector_store)} chunks memory mein load ho gaye.\n")
    print("Aap kuch bhi pooch sakte hain (e.g., 'SUV ka rate kya hai?', 'Cancellation fee kitni hai?')")
    print("Band karne ke liye 'exit' likhein.\n")

    # Step 3: Interactive loop - user jo poochega, RAG se jawab milega
    while True:
        question = input("Aapka Sawal: ").strip()
        if not question:
            continue
        if question.lower() in {"exit", "quit"}:
            print("Bye!")
            break

        # Relevant chunks dhoondhna (Retrieval)
        top_chunks = retrieve_top_chunks(client, question, vector_store, top_k=3)
        print("\n[RAG Retrieved Context]:")
        for c in top_chunks:
            print(f"  - {c}")

        # Context ke base par answer generate karna (Generation)
        answer = ask_rag(client, question, top_chunks)
        print(f"\nJawab: {answer}\n" + "-" * 55)


if __name__ == "__main__":
    main()
