// One source vector for all native icons, launch images and the Flutter header.
import fs from 'node:fs/promises';import path from 'node:path';import {createHash} from 'node:crypto';
const root=path.resolve(import.meta.dirname,'../..');const file=name=>path.join(root,name);
const hash=bytes=>createHash('sha256').update(bytes).digest('hex');
const source=await fs.readFile(file('assets/brand/bookwell.svg'));
const manifestFile=file('assets/brand/manifest.json');
if(process.argv.includes('--check')){
 const manifest=JSON.parse(await fs.readFile(manifestFile,'utf8'));
 if(manifest.sourceSha256!==hash(source))throw Error('Brand vector changed: regenerate assets.');
 for(const [name,expected]of Object.entries(manifest.files))if(hash(await fs.readFile(file(name)))!==expected)throw Error('Brand output drift: '+name);
 console.log(`Verified ${Object.keys(manifest.files).length} assets against the Bookwell source vector.`);
}else{
 const {default:sharp}=await import('sharp');const files={};
 async function write(name,bytes){await fs.mkdir(path.dirname(file(name)),{recursive:true});await fs.writeFile(file(name),bytes);files[name]=hash(bytes);}
 async function png(name,size,opaque=false){const image=sharp(source).resize(size,size);if(opaque)image.flatten({background:'#176b64'});await write(name,await image.png().toBuffer());}
 for(const[density,size]of Object.entries({mdpi:48,hdpi:72,xhdpi:96,xxhdpi:144,xxxhdpi:192}))await png(`android/app/src/main/res/mipmap-${density}/ic_launcher.png`,size,true);
 // Android adaptive foreground:66dp artwork inside the108dp layer safe area.
 const inset=await sharp(source).resize(264,264).png().toBuffer();
 await write('android/app/src/main/res/drawable-xxxhdpi/ic_launcher_foreground.png',await sharp({create:{width:432,height:432,channels:4,background:'#00000000'}}).composite([{input:inset,left:84,top:84}]).png().toBuffer());
 for(const[density,size]of Object.entries({mdpi:96,hdpi:144,xhdpi:192,xxhdpi:288,xxxhdpi:384}))await png(`android/app/src/main/res/drawable-${density}/bookwell_splash.png`,size);
 const catalog=JSON.parse(await fs.readFile(file('ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json'),'utf8'));
 for(const item of catalog.images){if(!item.filename)continue;const size=Math.round(parseFloat(item.size)*parseFloat(item.scale));await png('ios/Runner/Assets.xcassets/AppIcon.appiconset/'+item.filename,size,true);}
 for(const[filename,size]of [['LaunchImage.png',96],['LaunchImage@2x.png',192],['LaunchImage@3x.png',288]])await png('ios/Runner/Assets.xcassets/LaunchImage.imageset/'+filename,size);
 await png('assets/brand/bookwell-mark.png',144);
 await fs.writeFile(manifestFile,JSON.stringify({source:'Ahmed-Aladdin-Khidr/bookwell@87ae1223aa3fa00f538a400fe5c0aa2c739cdb00:theme/bookwell/assets/bookwell-mark.svg',sourceSha256:hash(source),background:'#176b64',surface:'#f6faf8',files},null,2)+'\n');
 console.log('Generated '+Object.keys(files).length+' matching Bookwell assets.');
}
