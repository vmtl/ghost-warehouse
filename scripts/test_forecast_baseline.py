import unittest
from datetime import date
from forecast_baseline import forecast, backtest, operating_dates, inventory_risk

class ForecastTests(unittest.TestCase):
    def test_insufficient(self):
        self.assertEqual(forecast([]), [])
        self.assertEqual(backtest([])["n"], 0)
    def test_calendar(self):
        self.assertEqual(next(operating_dates(date(2026,11,28))), date(2026,11,30))
    def test_balance(self):
        rows=[dict(operating_date=date(2026,11,28),new_orders=100,shipped_orders=80,closing_backlog=20)]*7
        points=forecast(rows, 5)
        self.assertEqual(len(points),120)
        self.assertEqual(points[2][3],40)
        self.assertEqual(points[3][3],400)
        self.assertEqual(backtest(rows)["n"],0)
    def test_inventory(self):
        self.assertEqual(inventory_risk(5, 0, {}, 2)["first_shortage_day"],3)

if __name__ == "__main__":
    unittest.main()
