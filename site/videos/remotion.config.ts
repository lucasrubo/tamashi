import { Config } from '@remotion/cli/config';
import { webpackOverride } from './webpack-override';

Config.overrideWebpackConfig(webpackOverride);
// A Tama é WebGL2: o Chrome headless precisa do ANGLE.
Config.setChromiumOpenGlRenderer('angle');
