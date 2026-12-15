"""Check generated CSVs and independently calculate both reporting checkpoints."""
import csv
from decimal import Decimal
from pathlib import Path

DATA = Path(__file__).resolve().parents[1] / "data"
KEYS = {"customers": "customer_id", "products": "product_id",
        "orders": "order_id", "order_items": "line_id"}
COUNTS = {"b1": (2, 2, 2, 3), "b2": (0, 0, 2, 2)}


def apply_batch(batch, state):
    for (entity, key), expected in zip(KEYS.items(), COUNTS[batch]):
        path = DATA / f"{batch}_{entity}.csv"
        if expected == 0:
            assert not path.exists(), path
            continue
        with path.open(encoding="utf-8", newline="") as stream:
            rows = list(csv.DictReader(stream))
        assert len(rows) == expected, path
        if batch == "b2" and entity == "order_items":
            assert rows[0] == rows[1]
        current = state[entity]
        for row in rows:
            record_id = row[key]
            version = (row["source_ts"], int(row["revision"]))
            if record_id in current and current[record_id][0] == version:
                assert current[record_id][1] == row, "Conflicting source version"
            if record_id not in current or version > current[record_id][0]:
                current[record_id] = (version, row)


def check(state, counts, expected_revenue):
    assert tuple(map(len, state.values())) == counts
    for _, order in state["orders"].values():
        assert order["customer_id"] in state["customers"]
    total = Decimal("0.00")
    for _, line in state["order_items"].values():
        assert line["product_id"] in state["products"]
        order = state["orders"][line["order_id"]][1]
        if order["status"].strip().upper() == "DELIVERED":
            total += Decimal(line["unit_price"]) * int(line["quantity"])
    assert total == Decimal(expected_revenue), total
    print(f"PASS: {counts[-1]} unique lines, delivered revenue {total}")


def main():
    state = {entity: {} for entity in KEYS}
    apply_batch("b1", state)
    check(state, (2, 2, 2, 3), "9.25")
    apply_batch("b2", state)
    check(state, (2, 2, 3, 4), "19.50")
    before_replay = {entity: records.copy() for entity, records in state.items()}
    apply_batch("b2", state)
    assert state == before_replay
    check(state, (2, 2, 3, 4), "19.50")


if __name__ == "__main__":
    main()
