"""Opt-in: DB_NAME=CGV_N4CheckoutTest_* CGV_RUN_SQL_TESTS=1 python -m unittest discover -s tests -v.

Writes fixtures only to the explicitly named disposable test DB. Never run on CGV_Nhom4.
"""
import os
import itertools
import threading
import unittest
from uuid import uuid4
from time import sleep
from concurrent.futures import ThreadPoolExecutor
from datetime import date, timedelta
from werkzeug.datastructures import MultiDict
import pyodbc

import app as routes
from db import query, execute, parse_error
from booking import create_order, get_order, save_combos, apply_promotion, pay_order, combo_catalog, owned_promotions

sequence = itertools.count(1)


@unittest.skipUnless(os.getenv('CGV_RUN_SQL_TESTS') == '1', 'Requires an explicit disposable SQL test database')
class CheckoutSQLTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        global sequence
        actual = query('SELECT DB_NAME() AS Name')[0]['Name']
        if not actual.startswith('CGV_N4CheckoutTest_'):
            raise RuntimeError('Refusing to write checkout fixtures outside the disposable test database')
        routes.app.config['TESTING'] = True
        last = query("SELECT MAX(N) AS N FROM (SELECT TRY_CAST(SUBSTRING(MaSuatChieu,3,8) AS INT)-8000 AS N FROM dbo.SUAT_CHIEU WHERE MaSuatChieu LIKE 'SC8%' UNION ALL SELECT TRY_CAST(SUBSTRING(MaKhuyenMai,3,8) AS INT) FROM dbo.KHUYEN_MAI WHERE MaKhuyenMai LIKE 'QK%' UNION ALL SELECT TRY_CAST(SUBSTRING(MaDonHang,4,7) AS INT) FROM dbo.DON_HANG WHERE MaDonHang LIKE 'QDH%') AS numbers")[0]['N']
        sequence = itertools.count((last or 0)+1)

    def setUp(self):
        self.client = routes.app.test_client()
        with self.client.session_transaction() as session:
            session['user'] = dict(ma='ND016', ten='Khách thử', vai_tro='KHACH_HANG', chi_nhanh=None, ten_chi_nhanh=None, la_quan_ly=False)
            session['csrf_token'] = 'valid'

    def new_order(self, create=True):
        n = next(sequence)
        sc = f'SC{8000+n}'
        execute("INSERT dbo.SUAT_CHIEU (MaSuatChieu,NgayChieu,KhungGioChieu,DinhDangChieu,LongTieng,MaPhim,MaChiNhanh,MaPhong) VALUES (?,?,'10:00','2D','N','PH001','CN01','P01')", (sc, date.today()+timedelta(days=30+n)))
        return create_order('ND016', sc, [('A01', 'NGUOI_LON')]) if create else sc

    def promo(self, kind='PHAN_TRAM', amount=10, owner='ND016', expired=False):
        code = f'QK{next(sequence):06d}'
        begin = date.today()-timedelta(days=10)
        end = date.today()-timedelta(days=1) if expired else date.today()+timedelta(days=10)
        execute('INSERT dbo.KHUYEN_MAI (MaKhuyenMai,Ten,NgayBatDau,NgayKetThuc,LoaiVoucher,GiaTriUuDai,ThongTinQua) VALUES (?,N\'Ưu đãi thử\',?,?,?,?,?)', (code, begin, end, kind, amount if kind else None, None if kind else 'Tặng một bắp'))
        execute('INSERT dbo.NHAN_KHUYEN_MAI VALUES (?,?)', (owner, code))
        return code

    def save(self, order, **quantities):
        save_combos(order, 'ND016', MultiDict(('combo_'+key, str(value)) for key,value in quantities.items()))

    def pay(self, order, method='MOMO', expected=None):
        total = get_order(order, 'ND016')['TongTien'] if expected is None else expected
        pay_order(order, 'ND016', method, total)

    def private_combo(self, order):
        code = 'QC' + uuid4().hex[:8]
        execute("INSERT dbo.COMBO (MaCombo,Ten,Gia,Loai) SELECT ?,Ten,Gia,Loai FROM dbo.COMBO WHERE MaCombo='CB01'", (code,))
        execute("INSERT dbo.DUOC_BAN_TAI (MaCombo,MaChiNhanh,SoLuongTonKho) VALUES (?,'CN01',2)", (code,))
        self.save(order, **{code: 1})
        return code

    def assert_payment_unchanged(self, order, combo, before):
        after = get_order(order, 'ND016')
        self.assertEqual(after['TrangThai'], 'CHO_THANH_TOAN')
        self.assertEqual(after['ThoiGianDat'], before['ThoiGianDat'])
        self.assertEqual(after['TongTien'], before['TongTien'])
        self.assertEqual(after['tickets'], before['tickets'])
        self.assertEqual(query("SELECT SoLuongTonKho AS N FROM dbo.DUOC_BAN_TAI WHERE MaChiNhanh='CN01' AND MaCombo=?", (combo,))[0]['N'], 2)

    def assertSQL(self, code, action):
        with self.assertRaises(pyodbc.Error) as caught:
            action()
        self.assertEqual(parse_error(caught.exception)[0], code, str(caught.exception))

    def test_complete_route_flow_and_no_new_order_on_back_or_refresh(self):
        sc = self.new_order(create=False)
        response = self.client.post('/dat-ve/'+sc, data={'csrf_token':'valid','ghe':'A01','loai_A01':'HSSV'})
        self.assertEqual(response.status_code, 303)
        self.assertTrue(response.location.endswith('/combo'))
        order = response.location.split('/')[2]
        stamp = get_order(order,'ND016')['ThoiGianDat']
        self.assertEqual(self.client.get(response.location).status_code, 200)
        saved = self.client.post(response.location, data={'csrf_token':'valid','combo_CB01':'2','price':'1'})
        self.assertEqual(saved.status_code, 303)
        self.assertEqual(self.client.get(saved.location).status_code, 200)
        self.assertEqual(self.client.get(response.location).status_code, 200)
        self.assertEqual(get_order(order,'ND016')['ThoiGianDat'], stamp)
        self.assertEqual(query('SELECT COUNT(*) AS N FROM dbo.VE WHERE MaSuatChieu=?',(sc,))[0]['N'],1)

    def test_no_combo_many_combos_edit_remove_and_stock_timing(self):
        order = self.new_order()
        stocks = {r['MaCombo']:r['SoLuongTonKho'] for r in combo_catalog(order,'ND016')}
        self.save(order)
        self.save(order, CB01=2, CB02=1)
        info = get_order(order,'ND016')
        self.assertEqual(info['TongTien'], info['TongVe']+info['TongCombo'])
        self.assertEqual(info['TongCombo'], sum(c['Gia']*c['SoLuong'] for c in info['combos']))
        self.assertEqual(stocks, {r['MaCombo']:r['SoLuongTonKho'] for r in combo_catalog(order,'ND016')})
        self.save(order, CB01=1, CB02=0)
        self.pay(order)
        self.assertEqual(combo_catalog(order,'ND016')[0]['SoLuongTonKho'],stocks['CB01']-1)
        self.assertSQL(54105, lambda:self.pay(order))
        self.assertSQL(54105, lambda:self.save(order))

    def test_percent_fixed_gift_and_remove(self):
        order = self.new_order(); self.save(order, CB01=1)
        before = get_order(order,'ND016')['TongTien']
        for kind, amount, discount in [('PHAN_TRAM',10,before//10),('TIEN_CO_DINH',2_000_000,before),(None,None,0)]:
            code = self.promo(kind,amount)
            apply_promotion(order,'ND016',code)
            info = get_order(order,'ND016')
            self.assertEqual(info['MucGiam'],discount)
            self.assertEqual(info['TongTien'],before-discount)
            if kind is None:
                self.assertIn('Tặng một bắp',self.client.get('/don-hang/'+order).get_data(as_text=True))
            apply_promotion(order,'ND016','')
            self.assertEqual(get_order(order,'ND016')['TongTien'],before)

    def test_rejected_combos_leave_previous_selection_intact(self):
        order = self.new_order(); self.save(order, CB01=1)
        old = get_order(order,'ND016')
        self.assertSQL(53001,lambda:self.save(order,CB01=2,CB04=1))
        self.assertSQL(53002,lambda:self.save(order,CB01=2147483647))
        self.assertEqual(get_order(order,'ND016')['combos'],old['combos'])
        self.assertEqual(get_order(order,'ND016')['TongTien'],old['TongTien'])

    def test_paid_receipt_keeps_frozen_total_after_combo_price_changes(self):
        order=self.new_order();self.save(order,CB01=1);self.pay(order,'THE')
        total=get_order(order,'ND016')['TongTien']
        old_price=query("SELECT Gia FROM dbo.COMBO WHERE MaCombo='CB01'")[0]['Gia']
        try:
            execute("UPDATE dbo.COMBO SET Gia=Gia+1000 WHERE MaCombo='CB01'")
            self.assertEqual(get_order(order,'ND016')['TongTien'],total)
            response=self.client.get('/don-hang/'+order)
            self.assertEqual(response.status_code,200)
            self.assertIn('Đã thanh toán',response.get_data(as_text=True))
        finally:execute("UPDATE dbo.COMBO SET Gia=? WHERE MaCombo='CB01'",(old_price,))

    def test_real_staff_crud_routes(self):
        sc=self.new_order(create=False)
        show=query('SELECT * FROM dbo.SUAT_CHIEU WHERE MaSuatChieu=?',(sc,))[0]
        with self.client.session_transaction() as session:
            session['user']=dict(ma='ND006',ten='Huy',vai_tro='NHAN_VIEN',chi_nhanh='CN01',ten_chi_nhanh='Đồng Khởi',la_quan_ly=False)
        data={key:str(show[key]) for key in ('MaSuatChieu','MaPhim','MaChiNhanh','MaPhong','NgayChieu','KhungGioChieu','DinhDangChieu','LongTieng')}
        data['csrf_token']='valid';data['LongTieng']='Y'
        self.assertEqual(self.client.get('/suat-chieu/'+sc+'/sua').status_code,200)
        self.assertEqual(self.client.post('/suat-chieu/'+sc+'/sua',data=data).status_code,303)
        self.assertEqual(query('SELECT LongTieng FROM dbo.SUAT_CHIEU WHERE MaSuatChieu=?',(sc,))[0]['LongTieng'],'Y')
        self.assertEqual(self.client.post('/suat-chieu/'+sc+'/xoa',data={'csrf_token':'valid'}).status_code,303)
        self.assertEqual(query('SELECT * FROM dbo.SUAT_CHIEU WHERE MaSuatChieu=?',(sc,)),[])
        self.assertEqual(self.client.post('/suat-chieu/them',data=data).status_code,303)
        # Có vé: SQL vẫn chặn sửa lịch và xóa dù người gọi bỏ qua các nút bị khóa.
        create_order('ND016',sc,[('A01','NGUOI_LON')])
        data['KhungGioChieu']='15:00:00'
        self.assertEqual(self.client.post('/suat-chieu/'+sc+'/sua',data=data).status_code,422)
        self.client.post('/suat-chieu/'+sc+'/xoa',data={'csrf_token':'valid'})
        self.assertTrue(query('SELECT * FROM dbo.SUAT_CHIEU WHERE MaSuatChieu=?',(sc,)))

    def test_invalid_promotion_owner_expiry_and_reuse(self):
        order = self.new_order()
        self.assertSQL(54106,lambda:apply_promotion(order,'ND016',self.promo(owner='ND011')))
        expired = self.promo(expired=True)
        self.assertSQL(53101,lambda:apply_promotion(order,'ND016',expired))
        promo = self.promo(); apply_promotion(order,'ND016',promo)
        other = self.new_order()
        self.assertSQL(54107,lambda:apply_promotion(other,'ND016',promo))
        self.assertTrue(next(p for p in owned_promotions(other,'ND016') if p['MaKhuyenMai']==promo)['LyDo'])
        apply_promotion(order,'ND016','');apply_promotion(other,'ND016',promo)

    def test_order_ownership_is_enforced_for_all_writes(self):
        order = self.new_order()
        for suffix in ['', '/combo', '/khuyen-mai']:
            with self.client.session_transaction() as session:session['user']={**session['user'], 'ma':'ND011'}
            response=self.client.post('/don-hang/'+order+suffix,data={'csrf_token':'valid','phuong_thuc':'MOMO','khuyen_mai':''})
            self.assertEqual(response.status_code,404)
        self.assertSQL(54104,lambda:save_combos(order,'ND011',MultiDict({'combo_CB01':'1'})))
        self.assertSQL(54104,lambda:apply_promotion(order,'ND011',''))
        self.assertSQL(54104,lambda:pay_order(order,'ND011','MOMO',0))

    def test_expiry_guard_and_redirect(self):
        sc = self.new_order(create=False)
        order = f'QDH{next(sequence):05d}'
        execute("INSERT dbo.DON_HANG (MaDonHang,MaKhachHang,ThoiGianDat) VALUES (?,'ND016',DATEADD(MINUTE,-dbo.fn_ThoiHanGiuCho()-1,SYSDATETIME()))",(order,))
        execute("INSERT dbo.VE (MaVe,GiaVe,MaSuatChieu,MaChiNhanh,MaPhong,SoGhe,MaDonHang,MaBangGia) SELECT ?, bg.GiaNiemYet,sc.MaSuatChieu,sc.MaChiNhanh,sc.MaPhong,'A01',?,bg.MaBangGia FROM dbo.SUAT_CHIEU AS sc JOIN dbo.BANG_GIA AS bg ON bg.DinhDangChieu=sc.DinhDangChieu AND bg.LoaiNgay=dbo.fn_LoaiNgay(sc.NgayChieu) AND bg.LoaiGhe='THUONG' AND bg.DoiTuongKhachHang='NGUOI_LON' WHERE sc.MaSuatChieu=?",('QV'+order,order,sc))
        self.assertSQL(51008,lambda:self.save(order,CB01=1))
        self.assertSQL(51008,lambda:apply_promotion(order,'ND016',''))
        self.assertSQL(51008,lambda:self.pay(order))
        self.assertEqual(self.client.get('/don-hang/'+order+'/combo').status_code,303)
        self.assertEqual(get_order(order,'ND016')['TrangThai'],'HET_HAN')
        self.assertEqual(get_order(order,'ND016')['tickets'],[])
        response = self.client.post('/don-hang/'+order, data={'csrf_token':'valid','phuong_thuc':'MOMO','expected_total':'0'})
        self.assertEqual(response.status_code, 409)
        self.assertIn('Đã quá thời gian giữ chỗ', response.get_data(as_text=True))

    def test_route_repeated_payment_redirects_to_paid_receipt(self):
        order = self.new_order(); combo = self.private_combo(order)
        data = {'csrf_token':'valid', 'phuong_thuc':'MOMO', 'expected_total':str(get_order(order,'ND016')['TongTien'])}
        self.assertEqual(self.client.post('/don-hang/'+order, data=data).status_code, 303)
        response = self.client.post('/don-hang/'+order, data=data, follow_redirects=True)
        self.assertEqual(response.history[0].status_code, 303)
        self.assertEqual(response.status_code, 200)
        self.assertIn('Đơn đã được thanh toán', response.get_data(as_text=True))
        self.assertEqual(query("SELECT SoLuongTonKho AS N FROM dbo.DUOC_BAN_TAI WHERE MaChiNhanh='CN01' AND MaCombo=?", (combo,))[0]['N'], 1)

    def test_changed_combo_price_requires_new_confirmation(self):
        order = self.new_order(); combo = self.private_combo(order)
        shown = get_order(order, 'ND016')['TongTien']
        execute('UPDATE dbo.COMBO SET Gia=Gia+1000 WHERE MaCombo=?', (combo,))
        current = get_order(order, 'ND016')
        self.assertSQL(54108, lambda:self.pay(order, expected=shown))
        response = self.client.post('/don-hang/'+order, data={'csrf_token':'valid','phuong_thuc':'MOMO','expected_total':str(shown)})
        self.assertEqual(response.status_code, 409)
        self.assertIn('Giá đã thay đổi', response.get_data(as_text=True))
        self.assertIn(f'name="expected_total" value="{current["TongTien"]}"', response.get_data(as_text=True))
        self.assert_payment_unchanged(order, combo, current)
        self.pay(order, expected=current['TongTien'])
        self.assertEqual(get_order(order, 'ND016')['TongTien'], current['TongTien'])

    def test_changed_promotion_value_requires_new_confirmation(self):
        order = self.new_order(); combo = self.private_combo(order)
        promo = self.promo(); apply_promotion(order, 'ND016', promo)
        shown = get_order(order, 'ND016')['TongTien']
        execute('UPDATE dbo.KHUYEN_MAI SET GiaTriUuDai=20 WHERE MaKhuyenMai=?', (promo,))
        current = get_order(order, 'ND016')
        self.assertNotEqual(current['TongTien'], shown)
        self.assertSQL(54108, lambda:self.pay(order, expected=shown))
        self.assert_payment_unchanged(order, combo, current)
        self.pay(order, expected=current['TongTien'])
        self.assertEqual(get_order(order, 'ND016')['TongTien'], current['TongTien'])

    def test_zero_total_can_be_confirmed(self):
        order = self.new_order()
        apply_promotion(order, 'ND016', self.promo('TIEN_CO_DINH', 2_000_000))
        self.assertEqual(get_order(order, 'ND016')['TongTien'], 0)
        self.pay(order, expected=0)
        self.assertEqual(get_order(order, 'ND016')['TrangThai'], 'DA_THANH_TOAN')

    def test_concurrent_combo_price_change_never_charges_unconfirmed_total(self):
        order = self.new_order(); combo = self.private_combo(order)
        shown = get_order(order, 'ND016')['TongTien']
        barrier = threading.Barrier(2)
        def edit_price():
            barrier.wait()
            # Mô phỏng người sửa giá gửi lại giao dịch đã bị SQL rollback vì deadlock.
            for attempt in range(3):
                try:
                    execute('UPDATE dbo.COMBO SET Gia=Gia+1000 WHERE MaCombo=?', (combo,))
                    return
                except pyodbc.Error as error:
                    if parse_error(error)[0] != 1205 or attempt == 2:
                        raise
                    sleep(0.05)
        def pay():
            barrier.wait()
            try:
                self.pay(order, expected=shown)
                return 'OK'
            except pyodbc.Error as error:
                return parse_error(error)[0]
        with ThreadPoolExecutor(2) as pool:
            edit = pool.submit(edit_price); paid = pool.submit(pay)
            result = paid.result(timeout=30); edit.result(timeout=30)
        current = get_order(order, 'ND016')
        if result == 'OK':
            self.assertEqual(current['TrangThai'], 'DA_THANH_TOAN')
            self.assertEqual(current['TongTien'], shown)
        else:
            self.assertEqual(result, 54108)
            self.assert_payment_unchanged(order, combo, current)

    def test_concurrent_payment_last_combo_and_duplicate_payment(self):
        first,second=self.new_order(),self.new_order()
        execute("UPDATE dbo.DUOC_BAN_TAI SET SoLuongTonKho=1 WHERE MaChiNhanh='CN01' AND MaCombo='CB01'")
        self.save(first,CB01=1);self.save(second,CB01=1)
        totals={order:get_order(order,'ND016')['TongTien'] for order in [first,second]}
        barrier=threading.Barrier(2)
        def pay(order):
            barrier.wait()
            try:pay_order(order,'ND016','MOMO',totals[order]);return 'OK'
            except pyodbc.Error as e:return parse_error(e)[0]
        try:
            with ThreadPoolExecutor(2) as pool:results=list(pool.map(pay,[first,second]))
            self.assertCountEqual(results,['OK',53002])
            winner=first if get_order(first,'ND016')['TrangThai']=='DA_THANH_TOAN' else second
            self.assertEqual(query("SELECT SoLuongTonKho AS N FROM dbo.DUOC_BAN_TAI WHERE MaChiNhanh='CN01' AND MaCombo='CB01'")[0]['N'],0)
            self.assertSQL(54105,lambda:self.pay(winner))
        finally:execute("UPDATE dbo.DUOC_BAN_TAI SET SoLuongTonKho=100 WHERE MaChiNhanh='CN01' AND MaCombo='CB01'")
