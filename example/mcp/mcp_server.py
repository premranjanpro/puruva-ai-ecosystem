"""
====================================================================
MCP SERVER EXAMPLE (Model Context Protocol) - Standalone (No DB)
====================================================================
MCP (Model Context Protocol) kya hota hai?
- MCP ek standard protocol hai jisse AI Agents external tools/data se
  connect hote hain (jaise USB-C port har device ke liye standard hota hai).
- Yeh file ek MCP SERVER hai jo apne tools expose karta hai.
- Koi bhi MCP Client (Claude, Antigravity, ya hamara mcp_client_example.py)
  is server se connect होकर tools list aur call kar sakta hai.
====================================================================
"""

from mcp.server.fastmcp import FastMCP  # Official MCP Python SDK

# FastMCP server initialize karte hain
mcp = FastMCP("CabHelperMCP")


@mcp.tool()
def get_vehicle_rates() -> dict:
    """Sabhi available vehicles aur unka per-km rate (INR) return karta hai."""
    # Standalone dictionary (koi database nahi hai)
    return {
        "bike": "Rs. 8 per km",
        "auto": "Rs. 12 per km",
        "sedan": "Rs. 18 per km",
        "suv": "Rs. 25 per km",
    }


@mcp.tool()
def estimate_trip_cost(distance_km: float, vehicle_type: str) -> dict:
    """Distance aur vehicle type ke basis par trip ka estimated cost batata hai."""
    rates = {"bike": 8, "auto": 12, "sedan": 18, "suv": 25}
    rate = rates.get(vehicle_type.lower())
    if rate is None:
        return {"error": f"Invalid vehicle_type '{vehicle_type}'. Choose from: bike, auto, sedan, suv."}

    return {
        "vehicle_type": vehicle_type.lower(),
        "distance_km": distance_km,
        "rate_per_km": rate,
        "total_cost_inr": distance_km * rate,
    }


if __name__ == "__main__":
    # MCP server ko stdio transport par start karte hain
    # (Client is script ko subprocess ki tarah launch karke baat karta hai)
    mcp.run(transport="stdio")
