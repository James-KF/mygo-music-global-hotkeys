async function run(action) {
  const process = host.spawn("bin/hotkeys", [action]);
  const line = await process.readLine();
  if (!line) throw new Error("辅助程序未启动，请确认 MyGo 版本和插件权限。");
  const result = JSON.parse(line);
  if (!result.ok) throw new Error(result.message);
  return result.message;
}

async function screen(action) {
  const title = "全局快捷键";
  if (host.platform !== "darwin") return {title, description:"目前支持 macOS 13 及以上版本。",sections:[]};
  try {
    if (action === "confirm") {
      return {title:"随 MyGo 自动启动", description:"将为当前用户添加启动项 dev.mygo.global-hotkeys。退出 MyGo 后释放快捷键。可在插件页关闭，卸载前请先关闭。",
        sections:[{title:"启动方式",links:[
          {title:"确认开启",page:"enable"},
          {title:"保持手动启动",page:"retry"}
        ]}]};
    }
    if (action === "enable" || action === "disable") await run("--"+action);
    const automatic = (await run(action === "record" ? "--record" : "--start")) === "auto";
    return {title, description:automatic ? "随 MyGo 自动启用。卸载前请先关闭自动启动。" : "本次已启动。重启 MyGo 后，打开此页即可再次启用。",
      sections:[{title:"播放控制",links:[
        {title:"设置快捷键…",subtitle:"播放与暂停、上一首、下一首 · 也可点菜单栏键盘图标",page:"record"},
        {title:automatic ? "关闭自动启动" : "随 MyGo 自动启动",subtitle:automatic ? "移除本用户的启动项" : "添加本用户的 LaunchAgent，退出播放器时释放快捷键",page:automatic ? "disable":"confirm"}
      ]}]};
  } catch (error) {
    return {title, description:"请在已安装插件中允许运行 bin/hotkeys，并开启 MyGo 的编程助手接口。"+String(error),
      sections:[{title:"快捷键",links:[{title:"重试",page:"retry"}]}]};
  }
}
export async function home() { return screen(""); }
export async function browse({page}={}) { return screen(page); }
