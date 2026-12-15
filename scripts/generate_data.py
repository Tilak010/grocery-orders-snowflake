"""Write the six immutable demo extracts under data/."""
import csv
from pathlib import Path

DATA = Path(__file__).resolve().parents[1] / "data"
HEADERS = {
    "customers": "customer_id,customer_name",
    "products": "product_id,product_name",
    "orders": "order_id,customer_id,order_date,status",
    "order_items": "line_id,order_id,product_id,quantity,unit_price",
}
T1 = "2026-01-10 12:00:00"
T2 = "2026-01-11 10:00:00"
NEW_LINE = ("L004", "O003", "P002", 3, "2.25", T2, 1)
BATCHES = {
    "b1": {
        "customers": [("C001", " Mira ", T1, 1), ("C002", "Dev", T1, 1)],
        "products": [("P001", "Rice", T1, 1), ("P002", "Milk", T1, 1)],
        "orders": [
            ("O001", "C001", "2026-01-10", "delivered", T1, 1),
            ("O002", "C002", "2026-01-10", " pending ", T1, 1),
        ],
        "order_items": [
            ("L001", "O001", "P001", 2, "3.50", T1, 1),
            ("L002", "O001", "P002", 1, "2.25", T1, 1),
            ("L003", "O002", "P001", 1, "3.50", T1, 1),
        ],
    },
    "b2": {
        "orders": [
            ("O003", "C001", "2026-01-11", "delivered", T2, 1),
            # Source clock has second precision. Revision 2 wins the tie.
            ("O002", "C002", "2026-01-10", "delivered", T1, 2),
        ],
        "order_items": [NEW_LINE, NEW_LINE],
    },
}


def main():
    DATA.mkdir(exist_ok=True)
    for batch, extracts in BATCHES.items():
        for entity, rows in extracts.items():
            path = DATA / f"{batch}_{entity}.csv"
            with path.open("w", encoding="utf-8", newline="") as stream:
                writer = csv.writer(stream, lineterminator="\n")
                writer.writerow([*HEADERS[entity].split(","), "source_ts", "revision"])
                writer.writerows(rows)
            print(f"{path.name}: {len(rows)} rows")


if __name__ == "__main__":
    main()
