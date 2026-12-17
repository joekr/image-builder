#!/usr/bin/env python3

# Copyright 2026 The Kubernetes Authors.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

import base64
import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest


SCRIPTS = Path(__file__).resolve().parent


class BootstrapTest(unittest.TestCase):
    def render(self, password, target):
        return subprocess.run(
            [str(SCRIPTS / "set_bootstrap.sh"), str(target)],
            cwd=SCRIPTS.parents[2],
            env=dict(os.environ, OPC_USER_PASSWORD=password),
            capture_output=True,
        )

    def test_literal_password(self):
        with tempfile.TemporaryDirectory() as directory:
            target = Path(directory) / "bootstrap.txt"
            password = """Example12/&$value'"`\\!π""" * 4
            result = self.render(password, target)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(target.stat().st_mode & 0o777, 0o600)
            script = target.read_text()
            encoded, = re.findall(r"FromBase64String\('([^']+)'\)", script)
            self.assertEqual(base64.b64decode(encoded, validate=True).decode(), password)
            self.assertNotIn(password, script)
            self.assertNotIn(encoded.encode(), result.stdout + result.stderr)

    def test_empty_password(self):
        with tempfile.TemporaryDirectory() as directory:
            target = Path(directory) / "bootstrap.txt"
            self.assertNotEqual(self.render("", target).returncode, 0)
            self.assertFalse(target.exists())


if __name__ == "__main__":
    unittest.main()
