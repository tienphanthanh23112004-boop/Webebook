(() => {
    'use strict';
    const root = document.getElementById('bulkImport'); if (!root) return;
    const $ = id => document.getElementById(id);
    const book = Number(new URLSearchParams(location.search).get('sachId'));
    let job = null, busy = false, poll = null, previewKey = '', previewPage = 0, previewCount = 0;
    const states = {Analyzing:'Đang phân tích',Review:'Chờ bạn kiểm tra',Importing:'Đang nhập chương',Completed:'Đã hoàn tất',CompletedWithErrors:'Có chương cần thử lại',Failed:'Cần kiểm tra file',Pending:'Chờ nhập',Imported:'Đã xuất bản',Skipped:'Đã bỏ qua',Unchanged:'Nội dung không đổi',Error:'Lỗi',Invalid:'File chương cần sửa'};
    function message(text, error = false) { $('importMessage').textContent = text; $('importMessage').className = error ? 'error' : ''; $('importMessage').hidden = !text; }
    function url(action, id) { const u = new URL(root.dataset.api, location.origin); u.searchParams.set('action',action); u.searchParams.set('book',String(book)); if(id)u.searchParams.set('id',id); return u; }
    async function api(action, body, id = job && job.Id) {
        const response = await fetch(url(action,id), {method:body === undefined?'GET':'POST',headers:body === undefined?{}:{'Content-Type':'application/json','X-Import-Token':root.dataset.token},body:body === undefined?undefined:JSON.stringify(body),cache:'no-store'});
        let result; try {result=await response.json();}catch{throw new Error('Phiên đăng nhập hết hạn hoặc máy chủ chưa phản hồi. Hãy tải lại trang.');}
        if(!response.ok)throw new Error(result.error || 'Không thể xử lý yêu cầu.'); return result;
    }
    function node(tag, text, className) {const el=document.createElement(tag);if(text!==undefined)el.textContent=text;if(className)el.className=className;return el;}
    function editable(chapter) {return !['Imported','Unchanged'].includes(chapter.State);}
    function editingAllowed() {return job && ['Review','Completed','CompletedWithErrors'].includes(job.State) && !busy;}
    function controls() {
        ['saveImportDraft','publishImport','numberChapters','selectAllChapters'].forEach(id=>$(id).disabled=!editingAllowed());
        $('analyzeImport').disabled=busy;
        $('retryImport').hidden=!job || job.State!=='Failed'; $('retryImport').disabled=busy;
    }
    function render() {
        $('importReview').hidden=false; $('jobState').textContent=states[job.State]||job.State;
        $('jobProgress').textContent=job.Filename+' · '+job.Chapters.length+' chương · '+(job.State==='Analyzing'?'Đã kiểm tra '+job.Scanned+' mục':job.Done+' chương đã xử lý');
        $('jobBar').max=Math.max(1,job.Chapters.filter(c=>c.Selected).length);$('jobBar').value=job.Done;
        $('jobBar').hidden=!['Analyzing','Importing'].includes(job.State);
        $('importWarnings').replaceChildren(...job.Warnings.map(text=>node('li',text)));
        if(job.Error) message(job.Error,true);
        const fragment=document.createDocumentFragment();
        job.Chapters.forEach(ch=>{
            const row=node('tr'); row.dataset.key=ch.Key;
            const choose=node('input');choose.type='checkbox';choose.checked=ch.Selected;choose.setAttribute('aria-label','Chọn '+ch.Title);choose.disabled=!editingAllowed()||!editable(ch);choose.addEventListener('change',()=>ch.Selected=choose.checked);
            const number=node('input');number.type='number';number.min='1';number.value=ch.Number||'';number.setAttribute('aria-label','Số chương '+ch.Title);number.disabled=choose.disabled;number.addEventListener('input',()=>ch.Number=Number(number.value));
            const title=node('input');title.type='text';title.maxLength=255;title.value=ch.Title;title.setAttribute('aria-label','Tên chương');title.disabled=choose.disabled;title.addEventListener('input',()=>ch.Title=title.value);
            const detail=node('div',job.Comic?ch.Pages+' trang ảnh':ch.Characters.toLocaleString('vi-VN')+' ký tự');const view=node('button','Xem trước');view.type='button';view.disabled=job.State==='Analyzing';view.addEventListener('click',()=>showChapter(ch));detail.appendChild(view);
            const action=node('select');action.setAttribute('aria-label','Xử lý khi trùng chương');[['skip','Bỏ qua'],['replace','Cập nhật']].forEach(([value,label])=>{const o=node('option',label);o.value=value;action.appendChild(o);});action.value=ch.Action;action.disabled=choose.disabled;action.addEventListener('change',()=>ch.Action=action.value);
            const status=node('div',states[ch.State]||ch.State);if(ch.Exists)status.appendChild(node('div','Đã có trên website'));
            if(ch.Warning)status.appendChild(node('div',ch.Warning,'import-row-warning'));if(ch.Error)status.appendChild(node('div',ch.Error,'import-row-error'));
            [choose,number,title,detail,action,status].forEach(content=>{const cell=node('td');cell.appendChild(content);row.appendChild(cell);});fragment.appendChild(row);
        });
        $('chapterRows').replaceChildren(fragment);controls();
        clearTimeout(poll);if(['Analyzing','Importing'].includes(job.State))poll=setTimeout(refresh,2000);
    }
    async function refresh() {try{job=await api('status',undefined,job.Id);render();if(!['Analyzing','Importing'].includes(job.State))await history();}catch(error){message(error.message,true);poll=setTimeout(refresh,5000);}}
    async function history() {
        const jobs=await api('list'); const selected=job&&job.Id;
        $('importHistory').replaceChildren(node('option','Chọn lượt nhập để tiếp tục…'));$('importHistory').firstChild.value='';
        jobs.forEach(j=>{const option=node('option',j.Filename+' — '+(states[j.State]||j.State));option.value=j.Id;$('importHistory').appendChild(option);});$('importHistory').value=selected||'';
    }
    function remember() {const u=new URL(location.href);u.searchParams.set('job',job.Id);window.history.replaceState(null,'',u);}
    function upload() {
        const file=$('importFile').files[0];if(!file)return message('Hãy chọn file cần nhập.',true);
        if(file.size>500*1024*1024)return message('File vượt 500 MB. Hãy chia thành nhiều gói.',true);
        if(!/\.(zip|txt|docx|epub)$/i.test(file.name))return message('Chỉ nhận ZIP, TXT, DOCX hoặc EPUB.',true);
        if(busy || (job && ['Analyzing','Importing'].includes(job.State)))return message('Hãy chờ lượt đang xử lý hoàn tất hoặc mở trang khác để nhập bộ mới.',true);
        busy=true;controls();message('Đang tải file…');$('uploadProgress').hidden=false;$('uploadProgress').value=0;
        const request=new XMLHttpRequest();request.open('POST',url('upload'));request.setRequestHeader('X-Import-Token',root.dataset.token);request.timeout=15*60*1000;
        request.upload.onprogress=e=>{if(e.lengthComputable)$('uploadProgress').value=Math.round(100*e.loaded/e.total);};
        request.onload=()=>{busy=false;controls();try{const result=JSON.parse(request.responseText);if(request.status<200||request.status>=300)throw new Error(result.error||'Không thể tải file.');job=result;remember();message('File đã nhận. Bạn có thể rời trang và mở lại lượt nhập này.');render();history().catch(e=>message(e.message,true));}catch(error){message(error.message||'Tải file thất bại.',true);}};
        request.onerror=request.ontimeout=()=>{busy=false;controls();message('Kết nối tải lên bị gián đoạn. Kiểm tra Lượt nhập gần đây trước khi tải lại.',true);};
        const data=new FormData();data.append('file',file);request.send(data);
    }
    async function save(publish) {
        if(!editingAllowed())return;
        const selected=job.Chapters.filter(c=>c.Selected&&editable(c));
        if(publish && !confirm('Nhập và xuất bản '+selected.length+' chương được chọn? '+selected.filter(c=>c.Action==='replace').length+' chương cho phép cập nhật nếu đã tồn tại.'))return;
        busy=true;controls();
        try {job=await api(publish?'commit':'edit',{revision:job.Revision,chapters:job.Chapters.map(c=>({Key:c.Key,Number:c.Number,Title:c.Title,Selected:c.Selected,Action:c.Action}))});message(publish?'Đã xác nhận. Hệ thống đang nhập các chương.':'Đã lưu danh sách kiểm tra.');remember();}
        catch(error){message(error.message,true);}finally{busy=false;render();}
    }
    async function showChapter(chapter) {
        try {
            const u=url('chapter',job.Id);u.searchParams.set('chapter',chapter.Key);const response=await fetch(u,{cache:'no-store'});const result=await response.json();if(!response.ok)throw new Error(result.error);
            $('previewTitle').textContent=chapter.Title;$('previewText').textContent=result.Text||'';$('previewText').hidden=job.Comic;$('previewImages').hidden=!job.Comic;
            previewKey=chapter.Key;previewPage=0;previewCount=result.Pages;if(job.Comic)previewImage();$('chapterPreview').showModal();
        }catch(error){message(error.message,true);}
    }
    function previewImage() {const u=url('page',job.Id);u.searchParams.set('chapter',previewKey);u.searchParams.set('page',String(previewPage));$('previewImage').src=u;$('previewPageCount').textContent=(previewPage+1)+' / '+previewCount;$('prevPreviewPage').disabled=previewPage===0;$('nextPreviewPage').disabled=previewPage>=previewCount-1;}
    $('analyzeImport').addEventListener('click',upload);$('saveImportDraft').addEventListener('click',()=>save(false));$('publishImport').addEventListener('click',()=>save(true));
    $('refreshImports').addEventListener('click',()=>history().catch(error=>message(error.message,true)));
    $('importHistory').addEventListener('change',async()=>{if(!$('importHistory').value)return;clearTimeout(poll);try{job=await api('status',undefined,$('importHistory').value);remember();render();message('');}catch(error){message(error.message,true);}});
    $('selectAllChapters').addEventListener('change',()=>{job.Chapters.filter(editable).forEach(c=>c.Selected=$('selectAllChapters').checked);render();});
    $('numberChapters').addEventListener('click',()=>{let number=Number($('startImportNumber').value);if(!Number.isInteger(number)||number<1)return message('Số bắt đầu phải là số nguyên dương.',true);job.Chapters.filter(c=>c.Selected&&editable(c)).forEach(c=>c.Number=number++);render();});
    $('retryImport').addEventListener('click',async()=>{try{job=await api('retry',{});render();message('Đang phân tích lại file đã tải.');}catch(error){message(error.message,true);}});
    $('closePreview').addEventListener('click',()=>$('chapterPreview').close());$('prevPreviewPage').addEventListener('click',()=>{previewPage--;previewImage();});$('nextPreviewPage').addEventListener('click',()=>{previewPage++;previewImage();});
    root.addEventListener('keydown',event=>{if(event.key==='Enter'&&['INPUT','SELECT'].includes(event.target.tagName))event.preventDefault();});
    (async()=>{try{if(!Number.isInteger(book)||book<1)throw new Error('Hãy mở Nhập truyện hàng loạt từ trang quản lý chương của một sách.');$('importBack').href='SuaNoiDungSach.aspx?id='+book;const info=await api('book');$('importBook').textContent=info.Title+' · '+(info.Comic?'Truyện tranh':'Truyện chữ');if(info.Comic){$('importFile').accept='.zip';$('formatHelp').textContent='ZIP ảnh, mỗi thư mục một chương. Tối đa 500 MB; ảnh JPG, PNG, GIF.';}await history();const id=new URLSearchParams(location.search).get('job');if(id){job=await api('status',undefined,id);if(job.Book!==book)throw new Error('Lượt nhập không thuộc sách này.');render();}controls();}catch(error){message(error.message,true);$('analyzeImport').disabled=true;}})();
})();
