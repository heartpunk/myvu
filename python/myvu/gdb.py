"""Observe the selected GDB frame at a stop chosen by the caller."""

from ayxg.eval import eval_adapter
from ayxg.expr import Declaration, TermSort
from ayxg.qfabv import QFAbvContext, QFAbvValuation
from oqqo import preimage


def capture(expressions):
    """Evaluate trusted read-only integer expressions while their bindings are live."""
    import gdb
    thread, frame = gdb.selected_thread(), gdb.selected_frame()
    pc = frame.pc()
    readings = {}
    for name, expression in expressions.items():
        value = gdb.parse_and_eval(expression)
        readings[name] = (int(value), str(value.type), 8 * value.type.sizeof)
    if (thread != gdb.selected_thread() or not frame.is_valid()
            or frame != gdb.selected_frame() or pc != frame.pc()):
        raise RuntimeError("GDB selection changed during observation")
    return readings


def valuation(readings):
    """Keep the source widths. AYXG rejects out-of-range unsigned readings."""
    context = QFAbvContext(tuple(Declaration(k, TermSort.bv(width))
                                for k, (_, _, width) in readings.items()))
    return QFAbvValuation(context, tuple(v for v, _, _ in readings.values()))


def observe(expressions, correspondence):
    """Return the concrete reading and a way to ask questions of this same view."""
    raw = capture(expressions)
    source = valuation(raw)
    adapter = correspondence(source.context)
    result = eval_adapter(adapter, source)
    if result is None:
        raise ValueError("stop outside the correspondence domain")
    return raw, result, lambda question: preimage(adapter, question)
