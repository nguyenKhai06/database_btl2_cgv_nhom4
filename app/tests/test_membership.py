"""Chạy từ app/: python -m unittest discover -s tests -v."""
from datetime import date
import unittest
from unittest.mock import patch

import pyodbc

import app as routes
import membership


def member_row(**changes):
    row = dict(MaKhachHang='ND011', Ten='Trương Hải Đăng', Email='dang.th@gmail.com',
               SDT='0912000011', MaThe='TV001', Diem=1250, NgayDangKy=date(2024, 1, 1),
               TongChiTieu=4_500_000, SoDon=8, Hang='VVIP')
    row.update(changes)
    return row


class MembershipTests(unittest.TestCase):
    def setUp(self):
        routes.app.config['TESTING'] = True
        self.client = routes.app.test_client()

    def login(self, role='KHACH_HANG', code='ND011'):
        with self.client.session_transaction() as session:
            session['user'] = dict(ma=code, ten='Trương Hải Đăng', vai_tro=role,
                                   chi_nhanh='CN01' if role == 'NHAN_VIEN' else None,
                                   ten_chi_nhanh=None, la_quan_ly=False)

    @patch('membership.query')
    def test_guest_must_login(self, query):
        response = self.client.get('/thanh-vien')
        self.assertEqual(response.status_code, 302)
        self.assertIn('/dang-nhap?next=/thanh-vien', response.location)
        query.assert_not_called()

    @patch('membership.query')
    def test_staff_cannot_view_customer_membership(self, query):
        self.login('NHAN_VIEN', 'ND006')
        response = self.client.get('/thanh-vien')
        self.assertEqual(response.status_code, 303)
        self.assertEqual(response.location, '/quan-ly')
        query.assert_not_called()

    @patch('membership.query')
    def test_customer_identity_always_comes_from_session(self, query):
        self.login()
        query.return_value = [member_row()]
        response = self.client.get('/thanh-vien?ma=ND012&khach_hang=ND012')
        self.assertEqual(response.status_code, 200)
        year = date.today().year
        self.assertEqual(query.call_args.args[1], (year, date(year, 1, 1), date(year + 1, 1, 1), 'ND011'))
        html = response.get_data(as_text=True)
        self.assertIn('1.250', html)
        self.assertIn('TV001', html)
        self.assertIn('VVIP', html)
        self.assertIn('aria-current="page">Thành viên', html)

    @patch('membership.query')
    def test_customer_without_card_has_no_fabricated_balance(self, query):
        self.login(code='ND016')
        query.return_value = [member_row(MaThe=None, Diem=None, NgayDangKy=None, Hang='THUONG', TongChiTieu=0, SoDon=0)]
        response = self.client.get('/thanh-vien')
        self.assertEqual(response.status_code, 200)
        html = response.get_data(as_text=True)
        self.assertIn('Chưa có thẻ', html)
        self.assertNotIn('TV001', html)
        self.assertNotIn('1.250', html)

    @patch('membership.query', side_effect=pyodbc.Error('08S01', 'Mất kết nối'))
    def test_database_failure_is_not_an_empty_success(self, query):
        self.login()
        response = self.client.get('/thanh-vien')
        self.assertEqual(response.status_code, 503)
        self.assertIn('role="alert"', response.get_data(as_text=True))
        self.assertNotIn('membership-card-code', response.get_data(as_text=True))

    @patch('membership.query', return_value=[])
    def test_deleted_customer_session_returns_not_found(self, query):
        self.login()
        self.assertEqual(self.client.get('/thanh-vien').status_code, 404)

    def test_rank_target_requires_both_money_and_orders(self):
        for amount, orders, remaining_amount, remaining_orders in [(4_000_000, 3, 0, 5), (1_000_000, 8, 3_000_000, 0)]:
            with self.subTest(amount=amount, orders=orders), patch('membership.query', return_value=[member_row(Hang='VIP', TongChiTieu=amount, SoDon=orders)]):
                result = membership.membership_summary('ND011', 2026)
                self.assertEqual(result['TenHang'], 'VIP')
                self.assertEqual(result['MucTieu']['tien_con_thieu'], remaining_amount)
                self.assertEqual(result['MucTieu']['don_con_thieu'], remaining_orders)

    @patch('membership.query')
    def test_unknown_sql_rank_is_not_silently_recomputed(self, query):
        query.return_value = [member_row(Hang='Lỗi: năm không hợp lệ')]
        result = membership.membership_summary('ND011', 2026)
        self.assertIsNone(result['Hang'])
        self.assertIsNone(result['MucTieu'])


if __name__ == '__main__':
    unittest.main()
