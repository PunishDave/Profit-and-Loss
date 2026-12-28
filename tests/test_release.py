"""Distribution checks; all CurseForge requests are simulated."""
import contextlib
import copy
import io
import json
import sys
import tempfile
import unittest
from email import policy
from email.parser import BytesParser
from pathlib import Path
from unittest.mock import patch
from urllib.error import HTTPError
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import curseforge
import package


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        addon = self.root / "ProfitAndLoss"
        addon.mkdir()
        self.toc = addon / "ProfitAndLoss.toc"
        self.toc.write_text("## Interface: 16001\n## Version: 0.4.5\n\nAddon.lua\n")
        (addon / "Addon.lua").write_text("-- addon\n")
        (addon / "private.txt").write_text("Do not package this")
        self.event = {"action": "published", "release": {
            "tag_name": "v0.4.5", "draft": False, "prerelease": False,
            "body": "A release note with $(shell) and `literal` text.",
        }}
        self.versions = [{"id": 456, "name": "1.60.1", "gameVersionTypeID": 88568}]

    def build(self, **kwargs):
        return package.build(self.root, **kwargs)

    def release_zip(self):
        return self.build(tag="v0.4.5", project_id="123")

    def test_install_layout_and_manifest_only(self):
        with ZipFile(self.build()) as archive:
            self.assertEqual(archive.namelist(), [package.TOC_NAME, "ProfitAndLoss/Addon.lua"])
            self.assertIsNone(archive.testzip())
            self.assertEqual(archive.read("ProfitAndLoss/Addon.lua"), b"-- addon\n")

    def test_project_metadata_only_changes_the_zip(self):
        original = self.toc.read_bytes()
        with ZipFile(self.release_zip()) as archive:
            info = package.metadata(archive.read(package.TOC_NAME).decode())
            self.assertEqual(info["X-Curse-Project-ID"], "123")
            self.assertEqual(info["Version"], "0.4.5")
        self.assertEqual(self.toc.read_bytes(), original)

    def test_icon_texture_is_packaged_with_its_subfolder(self):
        self.toc.write_text("## IconTexture: Interface\\AddOns\\ProfitAndLoss\\Media\\Icon.tga\n"
                            + self.toc.read_text())
        icon = self.root / "ProfitAndLoss" / "Media" / "Icon.tga"
        icon.parent.mkdir()
        icon.write_bytes(b"texture fixture")
        with ZipFile(self.release_zip()) as archive:
            self.assertEqual(archive.read("ProfitAndLoss/Media/Icon.tga"), icon.read_bytes())
            self.assertEqual(len(archive.namelist()), 3)
            self.assertNotIn("ProfitAndLoss/private.txt", archive.namelist())

    def test_missing_icon_texture_fails_the_build(self):
        self.toc.write_text("## IconTexture: Interface\\AddOns\\ProfitAndLoss\\Media\\Missing.tga\n"
                            + self.toc.read_text())
        with self.assertRaises(FileNotFoundError):
            self.build()

    def test_icon_metadata_cannot_leave_the_addon_folder(self):
        self.toc.write_text("## IconTexture: Interface\\AddOns\\ProfitAndLoss\\..\\private.tga\n"
                            + self.toc.read_text())
        (self.root / "private.tga").write_bytes(b"private")
        with self.assertRaisesRegex(ValueError, "leaves"):
            self.build()

    def test_repeated_builds_match(self):
        first = self.release_zip().read_bytes()
        self.assertEqual(first, self.release_zip().read_bytes())

    def test_wrong_tag_rejected_before_zip_written(self):
        with self.assertRaisesRegex(ValueError, "Release tag"):
            self.build(tag="v0.4.4")
        self.assertFalse((self.root / "dist").exists())

    def test_invalid_ids_rejected(self):
        for value in ("0", "-2", "project", "1/2"):
            with self.subTest(value=value), self.assertRaises(ValueError):
                self.build(project_id=value)

    def test_conflicting_project_rejected(self):
        self.toc.write_text(self.toc.read_text().replace("\n\n", "\n## X-Curse-Project-ID: 999\n\n"))
        with self.assertRaisesRegex(ValueError, "differs"):
            self.build(project_id="123")

    def test_missing_manifest_file_rejected(self):
        self.toc.write_text(self.toc.read_text() + "Missing.lua\n")
        with self.assertRaises(FileNotFoundError):
            self.build()

    def test_manifest_cannot_leave_addon_folder(self):
        (self.root / "private.lua").write_text("private")
        self.toc.write_text(self.toc.read_text() + "../private.lua\n")
        with self.assertRaisesRegex(ValueError, "leaves"):
            self.build()

    def test_interface_conversion(self):
        self.assertEqual(package.game_version("16001"), "1.60.1")
        with self.assertRaises(ValueError):
            package.game_version("16001, 120000")

    def test_configuration_all_missing_or_complete(self):
        self.assertIsNone(curseforge.configuration({}))
        env = dict(zip(curseforge.CONFIG_KEYS, ("123", "456", "fake-token")))
        self.assertEqual(curseforge.configuration(env), (123, 456, "fake-token"))

    def test_partial_configuration_fails(self):
        with self.assertRaisesRegex(ValueError, "CURSEFORGE_GAME_VERSION_ID"):
            curseforge.configuration({"CURSEFORGE_PROJECT_ID": "123"})

    def test_wrong_game_project_or_tag_prevents_upload(self):
        archive = self.release_zip()
        for project, version, tag in ((999, 456, "v0.4.5"), (123, 16001, "v0.4.5"),
                                      (123, 456, "v0.4.4")):
            event = copy.deepcopy(self.event)
            event["release"]["tag_name"] = tag
            with self.subTest(project=project, version=version, tag=tag), self.assertRaises(ValueError):
                curseforge.release_metadata(archive, event, project, version, self.versions)
        with self.assertRaisesRegex(ValueError, "1.60.1"):
            curseforge.release_metadata(archive, self.event, 123, 456,
                                        [{"id": 456, "name": "12.0.0"}])

    def test_same_version_name_on_another_client_is_rejected(self):
        with self.assertRaisesRegex(ValueError, "Forever"):
            curseforge.release_metadata(self.release_zip(), self.event, 123, 456,
                                        [{"id": 456, "name": "1.60.1", "gameVersionTypeID": 517}])

    def test_draft_is_rejected_and_prerelease_is_beta(self):
        archive = self.release_zip()
        self.event["release"]["draft"] = True
        with self.assertRaisesRegex(ValueError, "draft"):
            curseforge.release_metadata(archive, self.event, 123, 456, self.versions)
        self.event["release"].update(draft=False, prerelease=True)
        details = curseforge.release_metadata(archive, self.event, 123, 456, self.versions)
        self.assertEqual(details["releaseType"], "beta")

    def test_upload_contains_actual_zip_and_release_notes(self):
        archive = self.release_zip()
        requests = []

        def request(path, token, body=None, content_type=None):
            self.assertEqual(token, "fake-token")
            requests.append(path)
            if body is None:
                return self.versions
            message = BytesParser(policy=policy.default).parsebytes(
                f"Content-Type: {content_type}\r\nMIME-Version: 1.0\r\n\r\n".encode() + body)
            fields = {part.get_param("name", header="content-disposition"): part
                      for part in message.iter_parts()}
            details = json.loads(fields["metadata"].get_payload(decode=True))
            self.assertEqual(details["gameVersions"], [456])
            self.assertEqual(details["releaseType"], "release")
            self.assertEqual(details["changelog"], self.event["release"]["body"])
            self.assertEqual(fields["file"].get_payload(decode=True), archive.read_bytes())
            return {"id": 789}

        with contextlib.redirect_stdout(io.StringIO()) as output:
            self.assertEqual(curseforge.upload(archive, self.event, (123, 456, "fake-token"),
                                               request=request), 789)
        self.assertEqual(requests, [curseforge.VERSIONS_PATH, "/projects/123/upload-file"])
        self.assertNotIn("fake-token", output.getvalue())

    def test_dry_run_only_reads_versions(self):
        calls = []

        def request(path, token):
            calls.append(path)
            return self.versions

        with contextlib.redirect_stdout(io.StringIO()):
            curseforge.upload(self.release_zip(), self.event, (123, 456, "fake-token"),
                               dry_run=True, request=request)
        self.assertEqual(calls, [curseforge.VERSIONS_PATH])

    def test_api_uses_header_authentication(self):
        with patch("curseforge.urlopen") as opener:
            opener.return_value.__enter__.return_value = io.BytesIO(b'[{"id": 456}]')
            self.assertEqual(curseforge.api_request("/game/versions", "fake-token"), [{"id": 456}])
            request = opener.call_args.args[0]
            self.assertEqual(request.get_header("X-api-token"), "fake-token")
            self.assertNotIn("fake-token", request.full_url)

    def test_api_errors_never_print_token_or_response(self):
        error = HTTPError("https://example.com/?secret=fake-token", 403, "fake-token", {}, None)
        self.addCleanup(error.close)
        with patch("curseforge.urlopen", side_effect=error):
            with self.assertRaises(ValueError) as caught:
                curseforge.api_request("/game/versions", "fake-token")
        self.assertNotIn("fake-token", str(caught.exception))


if __name__ == "__main__":
    unittest.main()
