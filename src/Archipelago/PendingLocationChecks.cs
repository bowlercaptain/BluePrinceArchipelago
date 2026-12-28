using System.Collections.Generic;
using System.Linq;

namespace BluePrinceArchipelago.Archipelago;

internal sealed class PendingLocationChecks
{
    private readonly object _sync = new();
    private readonly HashSet<long> _ids = [];

    public bool Add(long id)
    {
        lock (_sync) return _ids.Add(id);
    }

    public void Restore(IEnumerable<long> ids)
    {
        lock (_sync) _ids.UnionWith(ids);
    }

    public bool Confirm(IEnumerable<long> ids)
    {
        lock (_sync)
        {
            bool removed = false;
            foreach (long id in ids)
                removed |= _ids.Remove(id);
            return removed;
        }
    }

    public bool Contains(long id)
    {
        lock (_sync) return _ids.Contains(id);
    }

    public long[] Snapshot()
    {
        lock (_sync) return _ids.OrderBy(id => id).ToArray();
    }

    public void Clear()
    {
        lock (_sync) _ids.Clear();
    }
}
