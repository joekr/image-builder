# Copyright 2026 The Kubernetes Authors.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at http://www.apache.org/licenses/LICENSE-2.0

import base64
import json
from pathlib import Path
import shlex
import tomllib
import unittest

from ansible.parsing.dataloader import DataLoader
from ansible.template import AnsibleEnvironment, Templar


class WindowsContainerdConfigTest(unittest.TestCase):
    def test_oci_recipe_changes_only_cni_bin_path_key(self):
        recipe = Path(__file__).resolve().parent.parent
        extra_vars = json.loads((recipe / "windows-2022.json").read_text())["ansible_extra_vars"]
        config_file = dict(arg.split("=", 1) for arg in shlex.split(extra_vars))["containerd_config_file"]
        playbook = recipe.parents[1] / "ansible/windows"
        role = playbook / "roles/runtimes"
        loader = DataLoader()
        loader.set_basedir(str(playbook))
        source = Path(loader.path_dwim_relative_stack(
            [str(role), str(role / "tasks"), str(playbook)], "templates", config_file
        ))
        stock = role / "templates/config.toml"

        for version in ("1.7.28", "2.0.6", "2.1.0", "2.3.7", "2.4.0"):
            with self.subTest(containerd=version):
                values = {
                    "allusersprofile": "D:/ProgramData",
                    "containerd_additional_settings": base64.b64encode(b"[custom]\nbin_dir = \"D:/opt/cni/bin\"").decode(),
                    "containerd_conf_dir": "D:/Program Files/containerd",
                    "containerd_version": version,
                    "packer_builder_type": "oracle-oci",
                    "pause_image": "pause:example",
                    "plugin_bin_dir": "D:/opt/cni/bin",
                    "plugin_conf_dir": "D:/etc/cni/net.d",
                }
                templar = Templar(loader=loader).copy_with_new_env(
                    environment_class=AnsibleEnvironment,
                    available_variables=values,
                    newline_sequence="\r\n",
                    searchpath=[str(source.parent), str(playbook)],
                )
                original = templar.do_template(stock.read_text(), escape_backslashes=False)
                rendered = templar.do_template(source.read_text(), escape_backslashes=False)
                expected = tomllib.loads(original)
                if version in ("2.1.0", "2.3.7", "2.4.0"):
                    cni = expected["plugins"]["io.containerd.cri.v1.runtime"]["cni"]
                    cni["bin_dirs"] = [cni.pop("bin_dir")]
                    self.assertIn('bin_dirs = ["D:/opt/cni/bin"]', [line.strip() for line in rendered.splitlines()])
                self.assertEqual(tomllib.loads(rendered), expected)


if __name__ == "__main__":
    unittest.main()
