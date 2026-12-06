"""Runs a list of VRoid-Character-MCP tool calls against a lab copy of VRoid Studio.

    <tool venv python> tools/vroid/drive.py --tool C:/Godot/vroidmcp/VRoid-MCP \
        --lab C:/Godot/vroidmcp/lab-217 --out OUT_DIR [--model name.vroid | --variant M00] BATCH.json

BATCH.json is a list of {"name": tool, "arguments": {...}, "as": label}. Each
call's answer is written to OUT_DIR/<nn>_<label>.json and its pictures beside
it. An argument written {"$from": label, "path": [key, index, ...]} takes that
value out of an earlier call's answer (an id the tool made up as it went). A tool that wants "expected_model" is given the model's token as it is at
that moment (it changes with every edit), unless the batch names one. It stops at the first failure,
unless that call has "may_fail": true.

Starts the tool's own stdio server (launch.py), which starts the lab's VRoid;
both stop when the batch ends. Never calls attach_open_vroid: that tool reaches
a real VRoid session, outside the lab.
"""
import argparse
import asyncio
import base64
import json
import os
import sys
from datetime import timedelta
from pathlib import Path

from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import stdio_client
from mcp.types import ImageContent, TextContent

REFUSED = {"attach_open_vroid", "detach_open_vroid", "run_batch"}


def resolve(value, answers):
    """Fills in {"$from": label, "path": [...]}: a value out of an earlier call's answer."""
    if isinstance(value, dict):
        if "$from" in value:
            found = answers[value["$from"]]
            for step in value.get("path", []):
                found = found[step]
            return found
        return {key: resolve(item, answers) for key, item in value.items()}
    if isinstance(value, list):
        return [resolve(item, answers) for item in value]
    return value


async def token(client):
    status = await client.call_tool("get_status")
    return json.loads(status.content[0].text)["model_token"]


async def run(args, batch):
    tool, lab, out = args.tool.resolve(), args.lab.resolve(), args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    temp = tool / "work" / "temp"
    temp.mkdir(parents=True, exist_ok=True)
    launch = [str(tool / "launch.py"), "--lab", str(lab)]
    if args.model:
        launch += ["--model", str(lab / "saves" / args.model)]
    else:
        launch += ["--variant", args.variant]
    parameters = StdioServerParameters(command=sys.executable, args=launch, cwd=str(tool),
                                       env={**os.environ, "TEMP": str(temp), "TMP": str(temp)})
    with (out / "server.log").open("a", encoding="utf-8") as log:
        async with stdio_client(parameters, errlog=log) as (read, write):
            async with ClientSession(read, write, read_timeout_seconds=timedelta(seconds=300)) as client:
                await client.initialize()
                wants_model = {tool.name for tool in (await client.list_tools()).tools
                               if "expected_model" in (tool.inputSchema.get("required") or [])}
                answers = {}
                for index, request in enumerate(batch):
                    name = request["name"]
                    if name in REFUSED:
                        raise SystemExit("refused: %s reaches outside the lab" % name)
                    arguments = resolve(dict(request.get("arguments", {})), answers)
                    if name in wants_model and arguments.get("expected_model", "$model") == "$model":
                        arguments["expected_model"] = await token(client)
                    label = "%02d_%s" % (index, request.get("as", name))
                    response = await client.call_tool(name, arguments)
                    blocks, pictures = [], 0
                    for block in response.content:
                        if isinstance(block, ImageContent):
                            path = out / ("%s_%d.png" % (label, pictures))
                            path.write_bytes(base64.b64decode(block.data, validate=True))
                            blocks.append({"picture": str(path)})
                            pictures += 1
                        elif isinstance(block, TextContent):
                            try:
                                blocks.append(json.loads(block.text))
                            except ValueError:
                                blocks.append(block.text)
                    if blocks and "as" in request:
                        answers[request["as"]] = blocks[0]
                    failed = response.isError or (blocks and isinstance(blocks[0], dict)
                                                  and blocks[0].get("ok") is False)
                    (out / (label + ".json")).write_text(
                        json.dumps(blocks, ensure_ascii=False, indent=1), encoding="utf-8")
                    brief = json.dumps(blocks, ensure_ascii=True)
                    print("%s %s %s" % ("FAIL" if failed else "ok  ", label, brief[:args.show]), flush=True)
                    if failed and not request.get("may_fail"):
                        return 1
    return 0


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--tool", type=Path, required=True)
    parser.add_argument("--lab", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--model", help="a .vroid in the lab's saves/ to open")
    parser.add_argument("--variant", choices=["F00", "M00"], default="M00",
                        help="the fresh base to start from when no --model is given")
    parser.add_argument("--show", type=int, default=300)
    parser.add_argument("batch", type=Path)
    options = parser.parse_args()
    raise SystemExit(asyncio.run(run(options, json.loads(options.batch.read_text(encoding="utf-8-sig")))))
