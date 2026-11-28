from contextlib import ExitStack
import unittest
from unittest.mock import patch

import pyodbc
from werkzeug.datastructures import MultiDict

import app as routes


class CheckoutRouteTests(unittest.TestCase):
    def setUp(self):
        routes.app.config['TESTING'] = True
        self.client = routes.app.test_client()
        with self.client.session_transaction() as session:
            session['user'] = dict(ma='ND016', ten='Khách thử', vai_tro='KHACH_HANG', chi_nhanh=None, ten_chi_nhanh=None, la_quan_ly=False)
            session['csrf_token'] = 'valid'
        self.order = dict(MaDonHang='DH1', TrangThai='CHO_THANH_TOAN', ConLaiGiay=600,
                          TongTien=100000, TongVe=100000, TongCombo=0, MucGiam=0,
                          MaKhuyenMai=None, tickets=[], combos=[])
        self.stack = ExitStack()
        self.addCleanup(self.stack.close)
        self.stack.enter_context(patch('app.cleanup_expired_orders'))
        self.stack.enter_context(patch('app.owned_promotions', return_value=[]))
        self.get_order = self.stack.enter_context(patch('app.get_order', return_value=self.order))
        self.pay = self.stack.enter_context(patch('app.pay_order'))

    def post(self, **kwargs):
        return self.client.post('/don-hang/DH1', data={'csrf_token': 'valid', 'phuong_thuc': 'MOMO', 'expected_total': '100000'}, **kwargs)

    def test_paid_order_post_redirects_without_payment(self):
        self.get_order.return_value = {**self.order, 'TrangThai': 'DA_THANH_TOAN'}
        response = self.post(follow_redirects=True)
        self.assertEqual(response.history[0].status_code, 303)
        self.assertEqual(response.status_code, 200)
        self.assertIn('Đơn đã được thanh toán', response.get_data(as_text=True))
        self.pay.assert_not_called()

    def test_expired_order_post_explains_timeout_without_payment(self):
        for status in ['HET_HAN', 'CHO_THANH_TOAN']:
            with self.subTest(status=status):
                self.get_order.return_value = {**self.order, 'TrangThai': status, 'ConLaiGiay': 0}
                response = self.post()
                self.assertEqual(response.status_code, 409)
                self.assertIn('Đã quá thời gian giữ chỗ', response.get_data(as_text=True))
        self.pay.assert_not_called()

    def test_state_changed_during_payment_is_read_again(self):
        for code in [54105, 51008]:
            for state in ['DA_THANH_TOAN', 'HET_HAN']:
                with self.subTest(code=code, state=state):
                    self.get_order.side_effect = [self.order, {**self.order, 'TrangThai': state, 'ConLaiGiay': 0}]
                    self.pay.side_effect = pyodbc.Error('42000', f'[SQL Server]State changed ({code}) (SQLExecDirectW)')
                    response = self.post()
                    if state == 'DA_THANH_TOAN':
                        self.assertEqual(response.status_code, 303)
                        with self.client.session_transaction() as session:
                            self.assertIn('Đơn đã được thanh toán', str(session['_flashes']))
                    else:
                        self.assertEqual(response.status_code, 409)
                        self.assertIn('Đã quá thời gian giữ chỗ', response.get_data(as_text=True))

    def test_failed_state_lookup_does_not_report_success(self):
        self.get_order.side_effect = [self.order, pyodbc.Error('08S01', 'Disconnected')]
        self.pay.side_effect = pyodbc.Error('42000', '[SQL Server]State changed (54105) (SQLExecDirectW)')
        self.assertEqual(self.post().status_code, 503)

    def test_missing_or_duplicate_total_is_rejected(self):
        for data in [MultiDict([('csrf_token', 'valid'), ('phuong_thuc', 'MOMO')]),
                     MultiDict([('csrf_token', 'valid'), ('phuong_thuc', 'MOMO'), ('expected_total', '1'), ('expected_total', '2')])]:
            response = self.client.post('/don-hang/DH1', data=data)
            self.assertEqual(response.status_code, 422)
        self.pay.assert_not_called()

    def test_price_conflict_displays_new_total_for_confirmation(self):
        self.pay.side_effect = pyodbc.Error('42000', '[SQL Server]Price changed (54108) (SQLExecDirectW)')
        self.get_order.side_effect = [self.order, {**self.order, 'TongTien': 120000}]
        response = self.post()
        self.assertEqual(response.status_code, 409)
        text = response.get_data(as_text=True)
        self.assertIn('Giá đã thay đổi', text)
        self.assertIn('name="expected_total" value="120000"', text)
        self.pay.assert_called_once_with('DH1', 'ND016', 'MOMO', '100000')

    def test_successful_payment_passes_displayed_total(self):
        self.assertEqual(self.post().status_code, 303)
        self.pay.assert_called_once_with('DH1', 'ND016', 'MOMO', '100000')
