"""CLI entrypoint for host-admin with a zero-framework hot path for hooks."""

from __future__ import annotations

import sys


def main(argv: list[str] | None = None) -> int:
    args = list(sys.argv[1:] if argv is None else argv)
    # Hot path: bypass cyclopts, pydantic, and pydantic_graph completely.
    if args[:2] == ["hooks", "handle"]:
        from host_admin.modules.hooks import fast_main

        return fast_main(args[2:])

    import cyclopts
    from host_admin.modules import hooks

    app = cyclopts.App(name="host-admin", help="Host administration CLI.")
    app.command(hooks.get_app(), name="hooks")
    app(args)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
