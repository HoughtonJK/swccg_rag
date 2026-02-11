import gradio as gr
from rag_tools import process_query

# Create the Gradio interface
with gr.Blocks( title="Star Wars Rules Guru") as demo:
    gr.Markdown("""
    # Star Wars Rules Guru
    Ask any rules question!
    """)
    
    with gr.Row():
        with gr.Column():
            question = gr.Textbox(
                label="What would you like to know about?",
                placeholder="e.g., How do asteroid rules work?",
                lines=3
            )
            with gr.Row():
                submit_btn = gr.Button("Ask")
        
        with gr.Column():
            response = gr.Textbox(
                label="Response",
                lines=10,
                show_copy_button=True
            )
    
    submit_btn.click(
        fn=process_query,
        inputs=question,
        outputs=response
    )
    
    question.submit(
        fn=process_query,
        inputs=question,
        outputs=response
    )

if __name__ == "__main__":
    demo.launch() 