import os
import pandas as pd
import psycopg2
from psycopg2.extras import execute_values
from dotenv import load_dotenv
from openai import OpenAI
import numpy as np
import re
import csv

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

def create_tables(conn):
    """Create necessary tables if they don't exist."""
    with conn.cursor() as cur:
        # Create the vector extension if it doesn't exist
        cur.execute("CREATE EXTENSION IF NOT EXISTS vector;")
        
        # Create the blog entries table
        cur.execute("""
            CREATE TABLE IF NOT EXISTS rules_pages (
                id SERIAL PRIMARY KEY,
                page_text TEXT,
                embedding vector(1536)
            );
        """)
    conn.commit()

def generate_embedding(text):
    print('generating embedding')
    """Generate embedding for the given text using OpenAI's API."""
    if not text or pd.isna(text):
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
        print(f"Text that failed: {text[:200]}...")  # Print first 200 chars of the text
        return None

def process_txt_and_store():
    """Process the txt file and store data in the database."""
    print("Starting to process TXT file...")
    pages = []
    txt_path = os.path.join(os.path.dirname(os.path.dirname(__file__)), 'data', 'swccg-rules.txt')
    print(f"Reading txt from: {txt_path}")
    
    with open(txt_path, 'r', encoding='utf-8') as txtfile:
        content = txtfile.read()
        
        # Process each row
        pages = re.split(r'Page \d+(?=[A-Z])', content)
        pages = [page.strip() for page in pages if page.strip()]

    print(f"Found {len(pages)} pages in text")
    
    # Connect to the database
    print("Connecting to database...")
    conn = get_db_connection()
    
    try:
        # Create tables
        print("Creating tables...")
        create_tables(conn)
        
        # Process each row
        print("Processing rows and generating embeddings...")
        with conn.cursor() as cur:
            for page in pages:
                print(f"\nProcessing page {page[0]}:")
                print(f"Description to embed: {page[:50]}...")
                
                # Generate embedding for the description
                embedding = generate_embedding(page)
                if embedding is None:
                    print("Warning: Could not generate embedding")
                    continue
                
                print("Embedding generated successfully")
                
                # Insert the data
                cur.execute("""
                    INSERT INTO rules_pages (page_text, embedding)
                    VALUES (%s, %s)
                """, (
                    page,
                    embedding
                ))
                
                # Print progress message
                preview = page[:100] + "..." if len(page) > 100 else page
                print(f"Successfully stored embedding for Page '{page[0]}': {preview}")
        
        conn.commit()
        print("\nSuccessfully processed and stored all entries.")
        
    except Exception as e:
        print(f"An error occurred: {e}")
        conn.rollback()
    finally:
        conn.close()

if __name__ == "__main__":
    process_txt_and_store() 