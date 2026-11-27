"""Asset registry. Each asset function builds parts at the origin and returns one joined object."""
ASSETS = {}


def asset(cat, col=None, interact=None, desc=""):
    """col: list of (size, loc) colliders in local space, or 'bbox' for the bounding box, or None.
    interact: optional dict exported as glTF extras (display name etc.)."""
    def deco(fn):
        ASSETS[fn.__name__] = dict(cat=cat, fn=fn, col=col, interact=interact, desc=desc or fn.__doc__ or "")
        return fn
    return deco
