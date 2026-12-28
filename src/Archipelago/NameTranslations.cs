using System.Collections.Generic;
namespace BluePrinceArchipelago.Archipelago;

internal static class NameTranslations
{
    private static Dictionary<string, string> _items = new();
    private static Dictionary<string, string> _publicItems = new();
    private static Dictionary<string, string> _locations = new();
    private static Dictionary<string, string> _publicLocations = new();

    public static void Load(Dictionary<string, string> items, Dictionary<string, string> locations)
    {
        _items = items ?? new();
        _publicItems = new();
        foreach (var pair in _items)
            _publicItems[pair.Value] = pair.Key;
        _locations = locations ?? new();
        _publicLocations = new();
        foreach (var pair in _locations)
            _publicLocations[pair.Value] = pair.Key;
    }

    public static string Item(string name) => name != null && _items.TryGetValue(name, out var original) ? original : name;

    public static string PublicItem(string name) => name != null && _publicItems.TryGetValue(name, out var publicName) ? publicName : name;

    public static string Location(string name) => name != null && _locations.TryGetValue(name, out var publicName) ? publicName : name;

    public static string OriginalLocation(string name) => name != null && _publicLocations.TryGetValue(name, out var original) ? original : name;

    public static string Display(string name, string locationName = null)
    {
        if (name == null) return null;
        if (name == locationName && _locations.TryGetValue(name, out var exactLocation)) return exactLocation;
        if (_publicItems.TryGetValue(name, out var item)) return item;
        if (_locations.TryGetValue(name, out var location)) return location;
        return name;
    }
}
