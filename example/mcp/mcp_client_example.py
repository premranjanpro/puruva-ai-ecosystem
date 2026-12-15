"""
====================================================================
MCP CLIENT + OPENAI EXAMPLE - Standalone (No DB)
====================================================================
Yeh script kaise kaam karti hai?
1. Yeh 'mcp_server.py' ko background mein stdio ke through start karti hai.
2. MCP Server se poochti hai: "Tumhare paas kaun-kaun se tools hain?" (list_tools)
3. Un MCP tools ko OpenAI ke format mein convert karke LLM ko deti hai.
4. Jab LLM kisi tool ko call karne ko bolta hai, toh yeh script MCP Server
   par 'call_tool' bhejti hai aur result wapas LLM ko dekar final answer leti hai.
====================================================================
"""

import asyncio
import json
import sys
from pathlib import Path
from openai import OpenAI
from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import stdio_client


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


async def run_mcp_demo():
    # Step 1: OpenAI client setup
    openai_client = OpenAI(api_key=load_api_key())

    # Step 2: MCP server (mcp_server.py) ko launch karne ki config
    server_script = str(Path(__file__).resolve().parent / "mcp_server.py")
    server_params = StdioServerParameters(
        command=sys.executable,  # Current Python interpreter use karega
        args=[server_script],
    )

    print("Step 1: MCP Server se connect ho rahe hain...\n")

    # Step 3: stdio_client se MCP server start karke session open karte hain
    async with stdio_client(server_params) as (read_stream, write_stream):
        async with ClientSession(read_stream, write_stream) as session:
            # MCP handshake initialize karna zaroori hota hai
            await session.initialize()

            # Step 4: MCP Server se available tools ki list mangna
            tools_response = await session.list_tools()
            print("Step 2: MCP Server se mile tools:")
            openai_tools = []
            for tool in tools_response.tools:
                print(f"  - {tool.name}: {tool.description}")
                # MCP tool schema ko OpenAI function tool format mein convert karna
                openai_tools.append({
                    "type": "function",
                    "function": {
                        "name": tool.name,
                        "description": tool.description or "",
                        "parameters": tool.inputSchema,
                    },
                })
            print()

            # Step 5: User ka sawal OpenAI LLM ko bhejna (MCP tools ke saath)
            user_query = "20 km ke liye SUV ka kitna kharcha aayega?"
            print(f"Step 3: User Query -> {user_query}\n")

            messages = [
                {"role": "system", "content": "You are a helpful assistant. Use MCP tools to answer."},
                {"role": "user", "content": user_query},
            ]

            response = openai_client.chat.completions.create(
                model="gpt-4o-mini",
                messages=messages,
                tools=openai_tools,
            )
            assistant_msg = response.choices[0].message
            messages.append(assistant_msg)

            # Step 6: Agar LLM ne MCP tool call kiya, toh MCP server par execute karna
            if assistant_msg.tool_calls:
                for tc in assistant_msg.tool_calls:
                    tool_name = tc.function.name
                    tool_args = json.loads(tc.function.arguments)
                    print(f"Step 4: LLM ne MCP tool call kiya -> {tool_name}({tool_args})")

                    # MCP Server par actual tool run karna
                    mcp_result = await session.call_tool(tool_name, arguments=tool_args)
                    result_text = mcp_result.content[0].text if mcp_result.content else "{}"
                    print(f"Step 5: MCP Server Output -> {result_text}\n")

                    messages.append({
                        "role": "tool",
                        "tool_call_id": tc.id,
                        "content": result_text,
                    })

                # Step 7: Final answer LLM se lena
                final_res = openai_client.chat.completions.create(
                    model="gpt-4o-mini",
                    messages=messages,
                )
                print(f"Step 6: Final Answer:\n{final_res.choices[0].message.content}")
            else:
                print(f"Direct Answer:\n{assistant_msg.content}")


if __name__ == "__main__":
    asyncio.run(run_mcp_demo())
