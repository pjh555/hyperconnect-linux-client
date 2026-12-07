# HyperConnect Linux Client (UI)

这是一个面向 Linux 的「妙享桌面 / HyperConnect」客户端 **UI 与控制器前端**。

本仓库只包含不涉及小米私有协议细节的客户端界面代码：

- `client/qml/Main.qml`：Qt Quick 界面
- `client/pc_cast_qml.py`：QML 控制器、设备状态、登录/连接/文件发送入口

## 不包含什么

为了保护互操作性研究中的私有协议细节，本仓库 **不包含**：

- `cast_backend.py` 及 `mishare_*` / `micont_*` / `mpt_*` 协议实现
- 小米 APK、`.so`、固件、签名文件
- 抓包、会话密钥、账号凭证、设备标识
- 任何可绕过设备授权的代码

协议后端维护在单独的私有仓库中。需要联调或评审的协作者可以向维护者申请只读访问。

## 运行

```bash
python3 -m venv .venv
. .venv/bin/activate
pip install -r requirements.txt
```

将私有仓库中的 `cast_backend.py` 放到 `client/` 下（或加入 `PYTHONPATH`），然后：

```bash
export PHONE_IP='<手机局域网 IP>'
export PHONE_PORT='<手机 KCP 端口，可选>'
export HYPERCONNECT_PC_ID='<本机设备 ID，可选>'
python3 client/pc_cast_qml.py
```

没有协议后端时，界面可以打开，但连接、镜像和文件发送不可用。

## 法律声明

本项目是独立的互操作性研究，与小米公司无隶属、授权或背书关系。

- 不包含或再分发小米的专有二进制、APK、共享库、密钥或用户数据
- 反向工程仅用于作者自有设备之间的互操作
- 使用前请自行确认所在地法律、软件许可和服务条款
- 不提供任何担保，使用风险自负

详见 `NOTICE` 和 `LICENSE`。
