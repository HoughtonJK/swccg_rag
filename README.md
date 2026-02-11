# Star Wars Guru
This is an app to ask rules questions for Star Wars Customizable Card Game using AI. It is built with Retrieval-Augmented Generation (RAG) to provide responses that directly reference relevant rules. Rules are stored in PostgreSQL with vector embeddings to provide more accurate responses.

## Prerequisites

- Python 3.8+
- PostgreSQL 12+ with pgvector extension (To install pgvector go here: https://github.com/pgvector/pgvector)
- OpenAI API key

## Installation

1. Clone project:
```bash
git clone https://github.com/HoughtonJK/swccg_rag.git
cd swccg_rag
```
2. Create .env file with the following:
```
OPENAI_API_KEY=your_api_key_here
DB_PWD=password_for_postgres
```

3. Run setup script. This may take a few minutes to install necessary dependancies.
```bash
./setup.sh
```

4. Run main execution script
```bash
./run.sh
```
5. Go to local URL: http://127.0.0.1:7860 to use the app.