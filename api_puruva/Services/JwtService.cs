using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;
using Microsoft.IdentityModel.Tokens;

namespace PruvaVoice.Api.Services;

public class JwtService(IConfiguration config)
{
    public string Create(Guid userId, string phone, string role, Guid? sessionId = null, int? ttlMinutes = null)
    {
        var key = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(config["Jwt:Secret"]!));
        var creds = new SigningCredentials(key, SecurityAlgorithms.HmacSha256);
        var claims = new List<Claim> {
            new Claim(ClaimTypes.NameIdentifier, userId.ToString()),
            new Claim(ClaimTypes.MobilePhone, phone),
            new Claim(ClaimTypes.Role, role)
        };
        if (sessionId.HasValue)
            claims.Add(new Claim("sid", sessionId.Value.ToString()));
        var exp = sessionId.HasValue
            ? DateTime.UtcNow.AddMinutes(ttlMinutes ?? 60)
            : DateTime.UtcNow.AddDays(30);
        var token = new JwtSecurityToken(claims: claims, expires: exp, signingCredentials: creds);
        return new JwtSecurityTokenHandler().WriteToken(token);
    }
}
