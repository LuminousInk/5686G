#!/usr/bin/env python3
import io, json, hashlib, unittest, os
from pathlib import Path
import fetch_polyhaven as f
import catalog_local_assets as c
from unittest.mock import patch
class PolyTests(unittest.TestCase):
    def test_strict_match(self):
        data={"a":{"type":1,"name":"Cracked oil-stained concrete"},"b":{"type":1,"name":"Weathered concrete"},"c":{"type":0,"name":"Desert sunset"},"d":{"type":1,"name":"Weathered red brick","license":"CC BY"}}
        s=f.shortlist(data)
        self.assertEqual([x["id"] for x in s["cracked-oil-concrete"]],["a"])
        self.assertEqual([x["id"] for x in s["golden-hour-desert"]],["c"])
        self.assertFalse(s["weathered-red-brick"])
    def test_api_mock(self):
        self.assertEqual(f.get_json(lambda url:io.BytesIO(b'{"a":1}'),f.API+"/assets"),{"a":1})
        with self.assertRaises(ValueError):f.get_json(lambda url:io.BytesIO(b'[]'),f.API+"/assets")
    def test_pbr_plan_and_reject_missing(self):
        r={"size":24,"md5":"a"*32,"url":"https://dl.polyhaven.org/file/m.png"}
        files={k:{"1k":{"png":r},"4k":{"png":r}} for k in ("Diffuse","nor_gl","Rough")}
        maps=f.plan_maps(files,1,"2k")
        self.assertTrue(all(m["resolution"]=="1k" for m in maps.values()))
        with self.assertRaises(ValueError):f.plan_maps({"Diffuse":files["Diffuse"]},1,"2k")
        with self.assertRaises(ValueError):f.checked_url("https://evil.example/x")
        with self.assertRaises(ValueError):f.checked_url("https://api.polyhaven.com@evil.example/x")
    def test_verify_dimensions_and_digest(self):
        data=b"\x89PNG\r\n\x1a\n"+b"\x00\x00\x00\x0dIHDR"+(1024).to_bytes(4,"big")*2
        m={"size":len(data),"md5":hashlib.md5(data).hexdigest(),"format":"png","resolution":"1k"}
        class MockPath:
            def open(self,*args):return io.BytesIO(data)
        self.assertEqual(f.verify_file(MockPath(),m)["dimensions"],(1024,1024))
        with self.assertRaises(ValueError):f.verify_file(MockPath(),dict(m,md5="f"*32))
        with self.assertRaises(ValueError):f.verify_file(MockPath(),dict(m,resolution="0k"))
class CatalogTests(unittest.TestCase):
    def test_actual_read_only_existing_root(self):
        root=Path(os.environ.get("ASSET_TEST_ROOT",str(Path(__file__).resolve().parent)))
        result=c.inventory(root,max_files=10000)
        self.assertFalse(result["errors"])
        self.assertEqual(result["number_of_files"],len(result["files"]))
        self.assertTrue(all(x["license"]=="unverified" and not x["eligible_for_import"] for x in result["files"]))
        self.assertEqual(result["total_bytes"],sum(x["bytes"] for x in result["files"]))
if __name__=="__main__":unittest.main()
