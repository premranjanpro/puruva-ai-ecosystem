using System.Text.RegularExpressions;
using Xunit;

namespace PruvaVoice.Api.Tests;

public class RouteHygieneTests
{
    private static string FindApiRoot()
    {
        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        while (dir != null)
        {
            var candidate = Path.Combine(dir.FullName, "api_puruva");
            if (Directory.Exists(candidate))
                return candidate;
            dir = dir.Parent;
        }
        throw new DirectoryNotFoundException("Could not locate api_puruva directory.");
    }

    [Fact]
    public void Kids_Endpoints_Should_Not_Have_Duplicate_Routes()
    {
        var apiRoot = FindApiRoot();
        var files = new List<string>();
        var kidsDir = Path.Combine(apiRoot, "Endpoints", "Kids");
        if (Directory.Exists(kidsDir))
            files.AddRange(Directory.GetFiles(kidsDir, "*.cs"));
        files.Add(Path.Combine(apiRoot, "Endpoints", "KidsSocialEndpoints.cs"));
        files.Add(Path.Combine(apiRoot, "Endpoints", "KidsRagEndpoints.cs"));

        var mapRegex = new Regex(@"\b(?:app|admin)\.Map(Get|Post|Put|Delete|Patch)\(\s*""([^""]+)""", RegexOptions.Compiled);
        var seen = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        var duplicates = new List<string>();

        foreach (var file in files.Where(File.Exists))
        {
            var lines = File.ReadAllLines(file);
            for (int i = 0; i < lines.Length; i++)
            {
                var m = mapRegex.Match(lines[i]);
                if (!m.Success) continue;
                var key = $"{m.Groups[1].Value.ToUpperInvariant()} {m.Groups[2].Value}";
                var loc = $"{Path.GetFileName(file)}:{i + 1}";
                if (seen.TryGetValue(key, out var firstLoc))
                {
                    duplicates.Add($"{key} (first at {firstLoc}, duplicate at {loc})");
                }
                else
                {
                    seen[key] = loc;
                }
            }
        }

        Assert.True(duplicates.Count == 0, "Duplicate routes found:\n" + string.Join("\n", duplicates));
    }

    [Fact]
    public void Kids_Admin_Routes_Must_Require_Admin_Auth()
    {
        var apiRoot = FindApiRoot();
        var files = new List<string>();
        var kidsDir = Path.Combine(apiRoot, "Endpoints", "Kids");
        if (Directory.Exists(kidsDir))
            files.AddRange(Directory.GetFiles(kidsDir, "*.cs"));
        files.Add(Path.Combine(apiRoot, "Endpoints", "KidsSocialEndpoints.cs"));

        var unguarded = new List<string>();
        var adminRouteRegex = new Regex(@"\bapp\.Map(Get|Post|Put|Delete|Patch)\(\s*""(/api/admin/[^""]+)""", RegexOptions.Compiled);

        foreach (var file in files.Where(File.Exists))
        {
            var lines = File.ReadAllLines(file);
            for (int i = 0; i < lines.Length; i++)
            {
                var m = adminRouteRegex.Match(lines[i]);
                if (m.Success)
                {
                    unguarded.Add($"{Path.GetFileName(file)}:{i + 1} -> {m.Groups[1].Value.ToUpperInvariant()} {m.Groups[2].Value}");
                }
            }
        }

        Assert.True(unguarded.Count == 0, "Admin routes registered on 'app' instead of 'admin' group:\n" + string.Join("\n", unguarded));
    }
}
