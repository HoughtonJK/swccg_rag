import os
import psycopg2
from dotenv import load_dotenv
from openai import OpenAI

# Load environment variables
load_dotenv()

# Initialize OpenAI client
client = OpenAI(api_key=os.getenv('OPENAI_API_KEY'))

def get_db_connection():
    """Create a connection to the PostgreSQL database."""
    return psycopg2.connect(
        dbname="swccg_rules",
        user="postgres",
        password=os.getenv("DB_PWD"),
        host="localhost",
        port='5432',
    )

def generate_embedding(text):
    """Generate embedding for the given text using OpenAI's API."""
    if not text:
        print("Warning: No text - skipping entry")
        return None
    try:
        response = client.embeddings.create(
            model="text-embedding-3-small",
            input=text
        )
        return response.data[0].embedding
    except Exception as e:
        print(f"Error generating embedding: {str(e)}")
        print(f"Text that failed: {text[:200]}...")
        return None

def search_similar_entries(query, limit=5):
    """Search for similar entries based on the query."""
    # Generate embedding for the query
    query_embedding = generate_embedding(query)
    
    # Connect to the database
    conn = get_db_connection()
    
    try:
        with conn.cursor() as cur:
            # Perform the similarity search
            cur.execute("""
                SELECT
                    page_text,
                    1 - (embedding <=> %s::vector) as similarity
                FROM rules_pages
                ORDER BY embedding <=> %s::vector
                LIMIT %s
            """, (query_embedding, query_embedding, limit))
            
            results = cur.fetchall()
            
            # Format the results
            formatted_results = []
            for row in results:
                formatted_results.append({
                    'page_text': row[0],
                    'similarity': row[1]
                })
            
            return formatted_results
            
    finally:
        conn.close()

def format_rag_prompt(relevant_entries):
    """Format the RAG prompt with context and question."""
    # Start with system instructions
    prompt = "You are a rules expert for Star Wars CCG. Use the provided rules pages to answer questions in as clear a manner as possible. Include relevent portions of rules to support your answer"

    # Add the relevant blog entries as context
    prompt += "\n\nRelevant pages:\n"
    for entry in relevant_entries:
        prompt += f"Content: {entry['page_text']}\n"

    return prompt

def get_llm_response(prompt, question):
    """Get response from OpenAI's API."""
    response = client.responses.create(
        model="gpt-3.5-turbo",
        input=[
            { "role": "developer", "content": prompt },
            { "role": "user", "content": question }
        ],
    )
    return response.output_text

def process_query(question):
    """Process a query and return the response with sources."""
    if not question.strip():
        return "Please enter a SWCCG rules question."
    
    # Search for relevant entries
    relevant_entries = search_similar_entries(question, limit=3)
    
    if not relevant_entries:
        return "I couldn't find any relevant rules for your question."
    
    # Format the RAG prompt
    prompt = format_rag_prompt(relevant_entries)
    
    # Get the response
    response = get_llm_response(prompt, question)
    
    # Format sources
    sources = "\n\nSources:\n" + "\n".join([
        f"- {entry['page_text'][:30]}... (Similarity: {entry['similarity']:.2f})"
        for entry in relevant_entries
    ])
    
    return response + sources 