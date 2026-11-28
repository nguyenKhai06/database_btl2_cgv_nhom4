import unittest
from unittest.mock import patch
import pyodbc
from werkzeug.datastructures import MultiDict

import app as routes
from booking import BookingError, save_combos, apply_promotion, pay_order


class CheckoutInputTests(unittest.TestCase):
    @patch('booking.execute_returning')
    def test_checkout_writes_retry_whole_transaction_after_deadlock(self, execute):
        deadlock = pyodbc.Error('40001', '[SQL Server]Deadlock victim (1205) (SQLExecDirectW)')
        for action in self.writes():
            execute.reset_mock()
            execute.side_effect = [deadlock, [{'SoDon': 1}]]
            action()
            self.assertEqual(execute.call_count, 2)
            self.assertEqual(execute.call_args_list[0], execute.call_args_list[1])

    @patch('booking.execute_returning')
    def test_checkout_deadlock_retry_is_bounded(self, execute):
        execute.side_effect = pyodbc.Error('40001', '[SQL Server]Deadlock victim (1205) (SQLExecDirectW)')
        for action in self.writes():
            execute.reset_mock()
            with self.assertRaises(pyodbc.Error):
                action()
            self.assertEqual(execute.call_count, 3)

    @patch('booking.execute_returning')
    def test_checkout_does_not_retry_business_or_connection_errors(self, execute):
        for error in [pyodbc.Error('42000', '[SQL Server]Stock (53002) (SQLExecDirectW)'),
                      pyodbc.Error('08S01', 'Connection lost')]:
            with self.subTest(error=error.args[0]):
                for action in self.writes():
                    execute.reset_mock()
                    execute.side_effect = error
                    with self.assertRaises(pyodbc.Error):
                        action()
                    execute.assert_called_once()

    def writes(self):
        return [lambda: pay_order('DH1', 'ND016', 'MOMO', 100000),
                lambda: save_combos('DH1', 'ND016', MultiDict({'combo_CB01': '1'})),
                lambda: apply_promotion('DH1', 'ND016', 'KM004')]

    @patch('booking.execute_returning')
    def test_invalid_confirmation_total_never_reaches_sql(self, execute):
        for raw in [None, '', '-1', '1.5', 'abc', '9' * 5000, '2147483648']:
            with self.subTest(raw=str(raw)[:20]), self.assertRaises(BookingError):
                pay_order('DH1', 'ND016', 'MOMO', raw)
        execute.assert_not_called()

    @patch('booking.execute_returning')
    def test_invalid_quantities_never_reach_sql(self, execute):
        for raw in ['-1', '1.5', 'abc', '', '2147483648', '9' * 5000]:
            with self.subTest(raw=raw[:20]), self.assertRaises(BookingError):
                save_combos('DH1', 'ND016', MultiDict({'combo_CB01':raw}))
        execute.assert_not_called()

    @patch('booking.execute_returning')
    def test_duplicate_fields_are_rejected(self, execute):
        with self.assertRaises(BookingError):
            save_combos('DH1', 'ND016', MultiDict([('combo_CB01', '1'), ('combo_CB01', '2')]))
        with self.assertRaises(BookingError):
            save_combos('DH1', 'ND016', MultiDict([('combo_CB01', '1'), ('combo_cb01', '2')]))
        execute.assert_not_called()

    @patch('booking.execute_returning')
    def test_only_ids_and_quantities_are_sent_not_browser_prices(self, execute):
        save_combos('DH1', 'ND016', MultiDict({'combo_CB01':'2', 'combo_CB02':'0', 'price':'1', 'total':'1'}))
        import json
        params = execute.call_args.args[1]
        self.assertEqual(params[:2], ('DH1', 'ND016'))
        self.assertEqual(json.loads(params[2]), [{'MaCombo': 'CB01', 'SoLuong': 2}])

    @patch('booking.execute_returning')
    def test_remove_promotion_uses_null(self, execute):
        apply_promotion('DH1', 'ND016', '')
        self.assertEqual(execute.call_args.args[1], ('DH1', 'ND016', None))

    @patch('app.get_order')
    def test_new_routes_reject_staff_and_missing_csrf(self, get_order):
        routes.app.config['TESTING'] = True
        client = routes.app.test_client()
        for path in ['/don-hang/DH1/combo', '/don-hang/DH1/khuyen-mai']:
            with client.session_transaction() as session:
                session['user'] = dict(ma='ND006', ten='Huy', vai_tro='NHAN_VIEN', chi_nhanh='CN01', ten_chi_nhanh=None, la_quan_ly=False)
            self.assertEqual(client.post(path).status_code, 303)
            with client.session_transaction() as session:
                session['user']['vai_tro'] = 'KHACH_HANG'
                session['csrf_token'] = 'valid'
            self.assertEqual(client.post(path).status_code, 400)
        get_order.assert_not_called()
